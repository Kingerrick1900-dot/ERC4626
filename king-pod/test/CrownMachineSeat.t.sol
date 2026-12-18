// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {CrownDualOracle} from "../src/CrownDualOracle.sol";
import {SegregatedUsdcPool} from "../src/SegregatedUsdcPool.sol";
import {CrownFeeHarvester} from "../src/CrownFeeHarvester.sol";
import {SovereignCreditEngineV2} from "../src/SovereignCreditEngineV2.sol";
import {CrownTermsBook} from "../src/CrownTermsBook.sol";
import {CodeBorrowGateway} from "../src/CodeBorrowGateway.sol";
import {RevenueObservatory} from "../src/RevenueObservatory.sol";
import {DeskPnLLedger} from "../src/DeskPnLLedger.sol";
import {SovereignCreditEngine} from "../src/SovereignCreditEngine.sol";

contract Tok {
    uint8 public immutable decimals;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    uint256 public totalSupply;

    constructor(uint8 d) {
        decimals = d;
    }

    function mint(address to, uint256 a) external {
        balanceOf[to] += a;
        totalSupply += a;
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

contract MockPool {
    address public token0;
    address public token1;
    uint160 public sqrtP;
    uint128 public liq;

    constructor(address a, address b, uint160 s, uint128 l) {
        token0 = a;
        token1 = b;
        sqrtP = s;
        liq = l;
    }

    function slot0() external view returns (uint160, int24, uint16, uint16, uint16, uint8, bool) {
        return (sqrtP, 0, 0, 0, 0, 0, true);
    }

    function liquidity() external view returns (uint128) {
        return liq;
    }
}

contract MockGate {
    mapping(address => bool) public proven;

    function set(address s, bool v) external {
        proven[s] = v;
    }

    function isProven(address s) external view returns (bool) {
        return proven[s];
    }
}

contract MockYkgv {
    mapping(address => uint256) public score;

    function set(address w, uint256 s) external {
        score[w] = s;
    }
}

interface ISwapLike {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256);
}

contract MockRouter2 {
    Tok public tin;
    Tok public tout;
    uint256 public rate;

    constructor(Tok a, Tok b, uint256 r) {
        tin = a;
        tout = b;
        rate = r;
    }

    function exactInputSingle(ISwapLike.ExactInputSingleParams calldata p) external returns (uint256 amountOut) {
        tin.transferFrom(msg.sender, address(this), p.amountIn);
        amountOut = (p.amountIn * rate) / 1e18;
        tout.mint(p.recipient, amountOut);
    }
}

contract MockPassport {
    function creditLimit(address) external pure returns (uint256) {
        return 1;
    }
}

contract CrownMachineSeatTest is Test {
    Tok usdc;
    Tok weth;
    Tok eusd;
    MockGate gate;
    MockYkgv ykgv;
    CrownDualOracle oracle;
    SegregatedUsdcPool pool;
    SovereignCreditEngineV2 v2;
    CrownTermsBook terms;
    CodeBorrowGateway gateway;
    DeskPnLLedger desk;
    CrownFeeHarvester harvester;
    RevenueObservatory observatory;
    MockPassport passport;

    address king = address(0xA11CE);
    address vault = address(0xFEE);
    address agent = address(0xB0B);

    function setUp() public {
        usdc = new Tok(6);
        weth = new Tok(18);
        eusd = new Tok(18);
        gate = new MockGate();
        ykgv = new MockYkgv();
        passport = new MockPassport();

        // sqrtP for 1 WETH = 3000 USDC: price raw = 3000e6 / 1e18 = 3e-9
        // sqrtPriceX96 = sqrt(price) * 2^96
        // Use a constructed pool; usdValue tested loosely via ready flag + USDC identity.
        MockPool p = new MockPool(address(weth), address(usdc), uint160(1 << 96), 1e18);

        oracle = new CrownDualOracle(address(usdc), address(gate), king, king);
        vm.prank(king);
        oracle.setPool(address(weth), address(p), 18);

        pool = new SegregatedUsdcPool(address(usdc), 1_000_000e6, king);
        v2 = new SovereignCreditEngineV2(address(usdc), address(oracle), address(ykgv), vault, king);
        terms = new CrownTermsBook(king);
        gateway = new CodeBorrowGateway(address(v2), address(terms), address(passport), address(0x7683), king);
        desk = new DeskPnLLedger(vault, king);

        MockRouter2 router = new MockRouter2(weth, usdc, 3000e6); // 1e18 weth -> 3000e6 usdc? rate/1e18 * 1e18 = 3000e6
        harvester = new CrownFeeHarvester(vault, address(router), king);
        observatory = new RevenueObservatory(
            address(v2), address(harvester), address(desk), address(pool), address(usdc), vault
        );

        usdc.mint(king, 10_000e6);
        weth.mint(king, 10 ether);
        weth.mint(agent, 2 ether);
        gate.set(king, true);
    }

    function test_capacity_is_200m_not_cash() public {
        (uint256 cap, uint256 cash,, uint256 free) = v2.noteCapacity();
        assertEq(cap, 200_000_000e6);
        assertEq(cash, 0);
        assertEq(free, 200_000_000e6);
        (uint256 oCap,,,,,,, uint256 oLiq) = observatory.snapshot();
        assertEq(oCap, 200_000_000e6);
        assertEq(oLiq, 0);
    }

    function test_self_loan_frozen_on_v1_and_v2() public {
        SovereignCreditEngine v1 = new SovereignCreditEngine(address(eusd), vault, king);
        assertTrue(v1.selfLoanFrozen());
        assertTrue(v2.selfLoanFrozen());
        eusd.mint(king, 1000 ether);
        vm.startPrank(king);
        eusd.approve(address(v1), type(uint256).max);
        v1.seatLiquidity(1000 ether);
        vm.expectRevert(SovereignCreditEngine.Frozen.selector);
        v1.openLine(king, 10 ether, 500, 30 days);
        vm.stopPrank();
    }

    function test_redemption_law_1to1_cap_breaker() public {
        vm.startPrank(king);
        usdc.approve(address(pool), type(uint256).max);
        pool.deposit(100e6);
        assertEq(pool.depth(), 100e6);
        assertTrue(pool.lawHolds());
        pool.redeem(40e6);
        assertEq(pool.credit(king), 60e6);
        assertEq(usdc.balanceOf(king), 10_000e6 - 60e6);
        pool.setBreaker(true);
        vm.expectRevert(SegregatedUsdcPool.Halt.selector);
        pool.deposit(1e6);
        pool.setBreaker(false);
        pool.setCap(60e6);
        vm.expectRevert(SegregatedUsdcPool.Cap.selector);
        pool.deposit(1e6);
        vm.stopPrank();
    }

    function test_oracle_no_dollar_peg_for_unknown() public {
        vm.expectRevert(CrownDualOracle.NoPool.selector);
        oracle.usdValue(address(0x9999), 1e18);
        assertEq(oracle.usdValue(address(usdc), 5e6), 5e6);
        assertFalse(oracle.poolPriceReady(address(0x9999)));
    }

    function test_pause_blocks_draw_before_arm() public {
        vm.prank(king);
        v2.setPaused(true);
        vm.prank(agent);
        vm.expectRevert(SovereignCreditEngineV2.Pause.selector);
        v2.draw(address(weth), 1 ether, 1e6);
    }

    function test_unarmed_blocks_draw() public {
        vm.prank(agent);
        vm.expectRevert(SovereignCreditEngineV2.Unarmed.selector);
        v2.draw(address(weth), 1 ether, 1e6);
    }

    function test_code_agent_draw_and_repay_treasury_first() public {
        vm.startPrank(king);
        usdc.approve(address(v2), type(uint256).max);
        v2.seatLiquidity(5_000e6);
        v2.setAgent(agent, true);
        v2.setCollateral(address(weth), 5_000, 10 ether, false);
        v2.setRate(agent, 200);
        v2.setDrawsArmed(true);
        vm.stopPrank();

        uint256 usd = oracle.usdValue(address(weth), 1 ether);
        assertTrue(usd > 0);

        vm.startPrank(agent);
        weth.approve(address(v2), type(uint256).max);
        uint256 fee = v2.draw(address(weth), 1 ether, 100e6);
        vm.stopPrank();

        assertEq(fee, 0.5e6); // 50 bps
        assertEq(usdc.balanceOf(agent), 100e6);
        assertEq(usdc.balanceOf(vault), 0.5e6);

        usdc.mint(agent, 10e6);
        vm.startPrank(agent);
        usdc.approve(address(v2), type(uint256).max);
        v2.repay(102e6); // 100 principal + 2 interest at 2%
        vm.stopPrank();
        assertEq(usdc.balanceOf(vault), 0.5e6 + 2e6);
        assertEq(weth.balanceOf(agent), 2 ether);
    }

    function test_circular_owner_rejected() public {
        vm.startPrank(king);
        usdc.approve(address(v2), type(uint256).max);
        v2.seatLiquidity(1_000e6);
        v2.setAgent(king, true);
        v2.setCollateral(address(weth), 5_000, 10 ether, false);
        v2.setDrawsArmed(true);
        weth.approve(address(v2), type(uint256).max);
        vm.expectRevert(SovereignCreditEngineV2.Frozen.selector);
        v2.draw(address(weth), 1 ether, 10e6);
        vm.stopPrank();
    }

    function test_fee_rail_harvest_to_vault() public {
        vm.startPrank(king);
        weth.approve(address(harvester), type(uint256).max);
        uint256 before = usdc.balanceOf(vault);
        harvester.swapRouteHarvest(address(weth), address(usdc), 500, 1 ether, 1);
        vm.stopPrank();
        // 3000 USDC out; hook 10bps=3; solver 5bps=1.5 → 4.5 to vault
        assertEq(usdc.balanceOf(vault), before + 4.5e6);
        assertEq(harvester.harvestedHook(), 3e6);
        assertEq(harvester.harvestedSolver(), 1.5e6);
        (uint256 cap, uint256 fees, uint256 solver,,,,,) = observatory.snapshot();
        assertEq(cap, 200_000_000e6);
        assertEq(fees, 3e6);
        assertEq(solver, 1.5e6);
    }

    function test_terms_machine_readable() public {
        vm.startPrank(king);
        terms.setRails(address(v2), address(passport), address(0x7683), address(oracle), address(pool));
        terms.publish("king-pod/deployments/borrower-terms.json", keccak256("terms-v1"));
        vm.stopPrank();
        (uint256 cap, uint256 r0, uint256 r2, uint256 r5, uint256 lb, uint256 le, uint256 lg,,,, bytes32 h) =
            terms.terms();
        assertEq(cap, 200_000_000e6);
        assertEq(r0, 0);
        assertEq(r2, 200);
        assertEq(r5, 500);
        assertEq(lb, 6000);
        assertEq(le, 6000);
        assertEq(lg, 2000);
        assertEq(h, keccak256("terms-v1"));
        (uint256 qCap, uint256 cash,,,,) = gateway.quote();
        assertEq(qCap, 200_000_000e6);
        assertEq(cash, 0);
    }

    function test_observatory_unverified_opex_zero() public {
        (,,,, uint256 opex, uint256 net,,) = observatory.snapshot();
        assertEq(opex, 0);
        assertEq(net, 0);
    }

    function test_desk_still_requires_moved_tokens() public {
        usdc.mint(king, 10e6);
        vm.startPrank(king);
        usdc.approve(address(desk), type(uint256).max);
        desk.postRealized(DeskPnLLedger.Source.SwapFee, address(usdc), 1e6, keccak256("uni"), keccak256("micro"));
        vm.stopPrank();
        assertEq(desk.realizedByAsset(address(usdc)), 1e6);
    }
}
