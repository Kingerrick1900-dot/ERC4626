// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {SovereignCreditEngine} from "../src/SovereignCreditEngine.sol";
import {DeskPnLLedger} from "../src/DeskPnLLedger.sol";

contract MockAsset {
    string public name = "eUSD";
    uint8 public immutable decimals = 18;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amt) external {
        totalSupply += amt;
        balanceOf[to] += amt;
    }

    function approve(address s, uint256 a) external returns (bool) {
        allowance[msg.sender][s] = a;
        return true;
    }

    function transfer(address to, uint256 a) external returns (bool) {
        balanceOf[msg.sender] -= a;
        balanceOf[to] += a;
        return true;
    }

    function transferFrom(address f, address t, uint256 a) external returns (bool) {
        uint256 al = allowance[f][msg.sender];
        if (al != type(uint256).max) allowance[f][msg.sender] = al - a;
        balanceOf[f] -= a;
        balanceOf[t] += a;
        return true;
    }
}

contract SovereignCreditEngineTest is Test {
    MockAsset asset;
    SovereignCreditEngine engine;
    DeskPnLLedger desk;
    address king = address(0xA11CE);
    address sink = address(0xFEE);
    address borrower = address(0xB0B);
    address stranger = address(0xBAD);

    function setUp() public {
        asset = new MockAsset();
        engine = new SovereignCreditEngine(address(asset), sink, king);
        desk = new DeskPnLLedger(sink, king);

        asset.mint(king, 1_000_000 ether);
        vm.startPrank(king);
        asset.approve(address(engine), type(uint256).max);
        engine.seatLiquidity(500_000 ether);
        engine.setLimits(100_000 ether, 7_000, 50, 100); // max line, 70% util, 0.5% fee, 1% funding
        vm.stopPrank();
    }

    function test_seat_and_redeem_real_liquidity() public {
        assertEq(engine.liquidity(), 500_000 ether);
        assertEq(engine.idle(), 500_000 ether);

        vm.prank(king);
        engine.withdrawLiquidity(100_000 ether);
        assertEq(engine.liquidity(), 400_000 ether);
        assertEq(asset.balanceOf(king), 600_000 ether);
    }

    function test_open_line_takes_origination_fee_to_sink() public {
        vm.prank(king);
        uint256 id = engine.openLine(borrower, 50_000 ether, 500, 365 days); // 5% borrower rate

        assertEq(id, 1);
        assertEq(asset.balanceOf(borrower), 50_000 ether);
        // 0.5% of 50k = 250
        assertEq(asset.balanceOf(sink), 250 ether);
        assertEq(engine.borrowed(), 50_000 ether);
        assertEq(engine.accruedFees(), 250 ether);
    }

    function test_repay_routes_spread_to_sink() public {
        vm.prank(king);
        uint256 id = engine.openLine(borrower, 10_000 ether, 500, 365 days); // 5% vs 1% funding
        // owed = 10k + 500 interest
        uint256 fee0 = asset.balanceOf(sink);

        asset.mint(borrower, 500 ether);
        vm.startPrank(borrower);
        asset.approve(address(engine), type(uint256).max);
        engine.repay(id, 10_500 ether); // full
        vm.stopPrank();

        // spread share of 500 interest = (500-100)/500 * 500 = 400
        assertEq(asset.balanceOf(sink), fee0 + 400 ether);
        (,,,,,, bool open) = engine.lines(id);
        assertFalse(open);
        assertEq(engine.borrowed(), 0);
    }

    function test_reject_circular_borrower() public {
        vm.prank(king);
        vm.expectRevert(SovereignCreditEngine.Frozen.selector);
        engine.openLine(king, 1_000 ether, 500, 30 days);

        vm.prank(king);
        vm.expectRevert(SovereignCreditEngine.Circular.selector);
        engine.openLine(sink, 1_000 ether, 500, 30 days);

        vm.prank(king);
        vm.expectRevert(SovereignCreditEngine.Circular.selector);
        engine.openLine(address(engine), 1_000 ether, 500, 30 days);
    }

    function test_utilization_cap() public {
        // book = 500k; 70% of 500k = 350k max borrowed approx
        vm.prank(king);
        engine.setLimits(400_000 ether, 7_000, 0, 0);
        vm.prank(king);
        vm.expectRevert(SovereignCreditEngine.Util.selector);
        engine.openLine(borrower, 360_000 ether, 300, 30 days);
    }

    function test_desk_requires_real_token_move() public {
        asset.mint(king, 1_000 ether);
        vm.startPrank(king);
        asset.approve(address(desk), type(uint256).max);
        uint256 id = desk.postRealized(
            DeskPnLLedger.Source.Arbitrage,
            address(asset),
            250 ether,
            keccak256("base-uni-v3"),
            keccak256("eth-usdc-arb")
        );
        vm.stopPrank();

        assertEq(id, 1);
        assertEq(desk.realizedByAsset(address(asset)), 250 ether);
        assertEq(desk.realizedBySource(DeskPnLLedger.Source.Arbitrage), 250 ether);
        assertEq(asset.balanceOf(address(desk)), 250 ether);

        vm.prank(king);
        desk.sweep(address(asset), 250 ether);
        assertEq(asset.balanceOf(sink), 250 ether);
    }

    function test_desk_rejects_zero_and_strangers() public {
        vm.prank(king);
        vm.expectRevert(DeskPnLLedger.Bad.selector);
        desk.postRealized(DeskPnLLedger.Source.Liquidation, address(asset), 0, bytes32(0), bytes32(0));

        vm.prank(stranger);
        vm.expectRevert(DeskPnLLedger.Auth.selector);
        desk.postRealized(DeskPnLLedger.Source.Liquidation, address(asset), 1 ether, bytes32(0), bytes32(0));
    }
}
