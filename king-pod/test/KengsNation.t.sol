// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {KengsCoin} from "../src/KengsCoin.sol";
import {CrownGusdBridge} from "../src/CrownGusdBridge.sol";
import {CrownAmericaCapacity} from "../src/CrownAmericaCapacity.sol";
import {YkgvRegistry} from "../src/YkgvRegistry.sol";
import {KengsAdjustable} from "../src/KengsAdjustable.sol";
import {KengsGrantEngine} from "../src/KengsGrantEngine.sol";
import {KengsLoanEngine} from "../src/KengsLoanEngine.sol";
import {CrownPassportNative} from "../src/CrownPassportNative.sol";
import {KengsFiatRail} from "../src/KengsFiatRail.sol";
import {KengsOilRail} from "../src/KengsOilRail.sol";

contract MockErc20 {
    string public name;
    uint8 public immutable decimals;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    constructor(string memory n, uint8 d) {
        name = n;
        decimals = d;
    }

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

contract MockGusd {
    MockErc20 public eusd;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    constructor(MockErc20 e) {
        eusd = e;
    }

    function wrap(uint256 amt, address to) external returns (uint256) {
        eusd.transferFrom(msg.sender, address(this), amt);
        totalSupply += amt;
        balanceOf[to] += amt;
        return amt;
    }

    function unwrap(uint256 amt, address to) external returns (uint256) {
        balanceOf[msg.sender] -= amt;
        totalSupply -= amt;
        eusd.transfer(to, amt);
        return amt;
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

contract KengsNationTest is Test {
    address king = address(this);
    address family = address(0xB0B);
    address merchant = address(0xCAFE);
    address bank = address(0xBA4);

    MockErc20 eusd;
    MockErc20 cb;
    MockErc20 weth;
    MockGusd gusd;
    CrownAmericaCapacity cap;
    KengsCoin keng;
    CrownGusdBridge bridge;
    YkgvRegistry ykgv;
    KengsAdjustable adj;
    KengsGrantEngine grants;
    KengsLoanEngine loans;
    CrownPassportNative passport;
    KengsFiatRail fiat;
    KengsOilRail oil;

    function setUp() public {
        eusd = new MockErc20("eUSD", 18);
        cb = new MockErc20("cbBTC", 8);
        weth = new MockErc20("WETH", 18);
        gusd = new MockGusd(eusd);
        cap = new CrownAmericaCapacity(address(eusd), king, 100_000_000_000_000 ether);
        keng = new KengsCoin(king);
        bridge = new CrownGusdBridge(address(eusd), address(gusd), address(cap), king);
        ykgv = new YkgvRegistry(king);
        adj = new KengsAdjustable(king);
        grants = new KengsGrantEngine(address(keng), king);
        grants.setAdjust(address(adj));
        keng.setMinter(address(grants), true);
        loans = new KengsLoanEngine(
            address(eusd), address(gusd), address(ykgv), address(0x71), address(0x72), address(0x73), king
        );
        loans.setAdjust(address(adj));
        passport = new CrownPassportNative(address(eusd), address(cb), address(weth), address(ykgv), king);
        fiat = new KengsFiatRail(address(keng), address(eusd), king);
        oil = new KengsOilRail(address(gusd), address(0x71), king);
    }

    function test_capacity_king_dial() public {
        assertEq(cap.mintCapacity(), 100_000_000_000_000 ether);
        assertEq(cap.unlockedCapacity(), 0);
        cap.setCapacity(120_000_000_000_000 ether, bytes32(uint256(1)));
        assertEq(cap.mintCapacity(), 120_000_000_000_000 ether);
        cap.unlockTranche(1_000_000 ether, bytes32(uint256(2)));
        assertEq(cap.unlockedCapacity(), 1_000_000 ether);
    }

    function test_bridge_wrap_unwrap_inside_cap() public {
        eusd.mint(king, 100 ether);
        eusd.approve(address(bridge), 100 ether);
        bridge.wrap(40 ether, king);
        assertEq(gusd.balanceOf(king), 40 ether);
        assertEq(bridge.countedInsideCap(), eusd.totalSupply());
        gusd.approve(address(bridge), 40 ether);
        bridge.unwrap(40 ether, king);
        assertEq(eusd.balanceOf(king), 100 ether);
        assertEq(gusd.balanceOf(king), 0);
    }

    function test_family_grant_stages_and_spend_rules() public {
        grants.openTranche(100_000_000 ether);
        grants.fund(200_000 ether);
        grants.setMerchant(merchant, true);

        vm.prank(family);
        grants.openFamily(bytes32(uint256(11)));
        assertEq(keng.balanceOf(family), 25_000 ether);

        vm.prank(family);
        vm.expectRevert(KengsGrantEngine.Cool.selector);
        grants.claimNext(false);

        vm.warp(block.timestamp + 90 days);
        vm.prank(family);
        grants.claimNext(false);
        assertEq(keng.balanceOf(family), 50_000 ether);

        vm.prank(family);
        grants.claimNext(true);
        assertEq(keng.balanceOf(family), 100_000 ether);

        vm.prank(family);
        keng.approve(address(grants), type(uint256).max);
        vm.prank(family);
        grants.spend(merchant, 10 ether, KengsGrantEngine.Category.Groceries);
        assertEq(keng.balanceOf(merchant), 10 ether);

        vm.prank(family);
        vm.expectRevert(KengsGrantEngine.Blocked.selector);
        grants.spend(merchant, 1 ether, KengsGrantEngine.Category.Gambling);
    }

    function test_individual_grant_and_cooldown() public {
        grants.openTranche(100_000_000 ether);
        grants.fund(50_000 ether);
        vm.prank(family);
        grants.openIndividual(bytes32(uint256(22)));
        assertEq(keng.balanceOf(family), 10_000 ether);
        vm.warp(block.timestamp + 90 days);
        vm.prank(family);
        grants.claimNext(false);
        assertEq(keng.balanceOf(family), 25_000 ether);
    }

    function test_micro_loan_pause_not_seize() public {
        ykgv.setScore(family, 10);
        eusd.mint(address(loans), 10_000 ether);
        vm.prank(family);
        uint256 id = loans.openMicro(1_000 ether);
        assertEq(eusd.balanceOf(family), 1_000 ether);
        assertEq(loans.loanRate(id), 0);
        loans.markMiss(id);
        loans.markMiss(id);
        loans.markMiss(id);
        assertTrue(loans.loanPaused(id));
        loans.reviewUnpause(id);
        assertFalse(loans.loanPaused(id));
    }

    function test_enterprise_repay_splits_five_percent() public {
        ykgv.setScore(family, 5);
        eusd.mint(address(loans), 100_000 ether);
        vm.prank(family);
        uint256 id = loans.openEnterprise(50_000 ether, 365 days, false);
        eusd.mint(family, 60_000 ether);
        vm.startPrank(family);
        eusd.approve(address(loans), type(uint256).max);
        loans.repay(id, 10_000 ether);
        vm.stopPrank();
        assertEq(eusd.balanceOf(address(0x72)), 250 ether);
        assertEq(eusd.balanceOf(address(0x73)), 250 ether);
        assertEq(eusd.balanceOf(address(0x71)), 9_500 ether);
    }

    function test_passport_borrow_and_pause() public {
        ykgv.setScore(family, 10); // limit = 10e18 * 50% = 5e18
        eusd.mint(address(passport), 100 ether);
        vm.prank(family);
        passport.borrow(5 ether);
        assertEq(eusd.balanceOf(family), 5 ether);
        vm.prank(family);
        vm.expectRevert(CrownPassportNative.Ltv.selector);
        passport.borrow(1);
    }

    function test_adjustable_cpi_scales_grant() public {
        adj.setCpi(15_000);
        assertEq(adj.scaleGrant(100_000 ether), 150_000 ether);
        adj.setRates(0, 300, 500);
        assertEq(adj.sovereignRateBps(), 300);
        vm.expectRevert(KengsAdjustable.Rate.selector);
        adj.setRates(0, 500, 500);
    }

    function test_fiat_redeem_requires_bank_kyc() public {
        keng.mint(family, 5 ether);
        eusd.mint(address(fiat), 5 ether);
        fiat.setBank(bank, true);
        vm.prank(family);
        keng.approve(address(fiat), 5 ether);
        vm.prank(family);
        vm.expectRevert(KengsFiatRail.Kyc.selector);
        fiat.redeem(5 ether, bank);

        vm.prank(bank);
        fiat.setKyc(family, true);
        vm.prank(family);
        fiat.redeem(5 ether, bank);
        assertEq(eusd.balanceOf(family), 5 ether);
        assertEq(keng.balanceOf(family), 0);
    }

    function test_oil_settles_in_gusd() public {
        oil.setPrice(80 ether);
        // mint gusd by wrap
        eusd.mint(family, 160 ether);
        vm.startPrank(family);
        eusd.approve(address(gusd), 160 ether);
        gusd.wrap(160 ether, family);
        gusd.approve(address(oil), 160 ether);
        uint256 paid = oil.settle(2);
        vm.stopPrank();
        assertEq(paid, 160 ether);
        assertEq(gusd.balanceOf(address(0x71)), 160 ether);
    }

}
