// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {CrownSignedToll} from "../src/CrownSignedToll.sol";
import {LaunchFeeHook} from "../src/LaunchFeeHook.sol";

contract Tok {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    function mint(address to, uint256 a) external { balanceOf[to] += a; }
    function approve(address s, uint256 a) external returns (bool) { allowance[msg.sender][s] = a; return true; }
    function transfer(address to, uint256 a) external returns (bool) {
        balanceOf[msg.sender] -= a; balanceOf[to] += a; return true;
    }
    function transferFrom(address f, address t, uint256 a) external returns (bool) {
        uint256 al = allowance[f][msg.sender];
        if (al != type(uint256).max) allowance[f][msg.sender] = al - a;
        balanceOf[f] -= a; balanceOf[t] += a; return true;
    }
    function decimals() external pure returns (uint8) { return 6; }
    function totalSupply() external pure returns (uint256) { return 0; }
}

contract CrownSignedTollTest is Test {
    Tok usdc;
    CrownSignedToll toll;
    LaunchFeeHook hook;
    address king = address(0xA11CE);
    address ctr = address(0xFEE);
    uint256 payerPk = 0xB0B;
    address payer;

    function setUp() public {
        payer = vm.addr(payerPk);
        usdc = new Tok();
        toll = new CrownSignedToll(ctr, king);
        hook = new LaunchFeeHook(ctr, king);
        usdc.mint(payer, 1_000_000e6);
        vm.prank(payer);
        usdc.approve(address(toll), type(uint256).max);
    }

    function _quote(uint8 lane, uint256 gross) internal view returns (CrownSignedToll.Quote memory q) {
        q = CrownSignedToll.Quote({
            payer: payer,
            asset: address(usdc),
            gross: gross,
            fee: toll.feeFor(lane, gross),
            deadline: block.timestamp + 1 hours,
            lane: lane,
            quoteId: keccak256(abi.encode(payer, gross, lane, block.timestamp))
        });
    }

    function _sign(CrownSignedToll.Quote memory q) internal view returns (bytes memory) {
        bytes32 digest = toll.quoteDigest(q);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(payerPk, digest);
        return abi.encodePacked(r, s, v);
    }

    function test_preview_borrow_discloses_fee_and_net() public {
        (uint256 fee, uint256 net, address recipient) = toll.preview(4, 100_000e6);
        assertEq(fee, 250e6); // 25 bps
        assertEq(net, 99_750e6);
        assertEq(recipient, ctr);
    }

    function test_signed_swap_toll_pays_ctr() public {
        CrownSignedToll.Quote memory q = _quote(1, 100_000e6);
        toll.settle(q, _sign(q));
        assertEq(usdc.balanceOf(ctr), 300e6); // 30 bps of 100k
        assertEq(usdc.balanceOf(payer), 1_000_000e6 - 300e6);
    }

    function test_internal_wallet_rejected() public {
        usdc.mint(king, 1_000e6);
        vm.prank(king);
        usdc.approve(address(toll), type(uint256).max);
        CrownSignedToll.Quote memory q = CrownSignedToll.Quote({
            payer: king,
            asset: address(usdc),
            gross: 1_000e6,
            fee: toll.feeFor(1, 1_000e6),
            deadline: block.timestamp + 1 hours,
            lane: 1,
            quoteId: keccak256("internal")
        });
        // king cannot sign as external; settle checks internalWallet first after sig... internal checked before sig
        vm.expectRevert(CrownSignedToll.Internal.selector);
        toll.settle(q, hex"");
    }

    function test_replay_rejected() public {
        CrownSignedToll.Quote memory q = _quote(3, 50_000e6);
        bytes memory sig = _sign(q);
        toll.settle(q, sig);
        vm.expectRevert(CrownSignedToll.Replay.selector);
        toll.settle(q, sig);
    }

    function test_launch_fee_split_5_95() public {
        address coin = address(0xC01);
        address creator = address(0xC8EA);
        vm.prank(king);
        hook.register(coin, creator);
        usdc.mint(payer, 10_000e6);
        vm.startPrank(payer);
        usdc.approve(address(hook), type(uint256).max);
        hook.split(coin, address(usdc), 10_000e6);
        vm.stopPrank();
        assertEq(usdc.balanceOf(ctr), 500e6);
        assertEq(usdc.balanceOf(creator), 9_500e6);
    }
}
