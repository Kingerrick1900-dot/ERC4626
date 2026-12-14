// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {RoutedCreditAdapter} from "../src/RoutedCreditAdapter.sol";

contract MockTok {
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amt) external {
        balanceOf[to] += amt;
        totalSupply += amt;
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

contract RoutedCreditAdapterTest is Test {
    MockTok eusd;
    MockTok gusd;
    RoutedCreditAdapter adapter;
    address vault = address(0xA11);

    function setUp() public {
        eusd = new MockTok();
        gusd = new MockTok();
        adapter = new RoutedCreditAdapter(address(eusd), address(gusd), vault, address(this));
        eusd.mint(address(this), 500_000_000 ether);
        gusd.mint(address(this), 10_000_000 ether);
        eusd.approve(address(adapter), type(uint256).max);
        gusd.approve(address(adapter), type(uint256).max);
    }

    function test_seat_splits_cold_and_active() public {
        adapter.seatMatched(500_000_000 ether);
        assertEq(adapter.matchedEusd(), 500_000_000 ether);
        assertEq(adapter.coldEusd(), 150_000_000 ether);
        assertEq(adapter.activeEusd(), 350_000_000 ether);
        assertEq(eusd.balanceOf(address(adapter)), 500_000_000 ether);
    }

    function test_self_loan_pays_vault_from_seated_gusd() public {
        adapter.seatMatched(500_000_000 ether);
        adapter.seatGusd(10_000_000 ether);
        adapter.openSelfLoan(10_000_000 ether);
        assertEq(gusd.balanceOf(vault), 10_000_000 ether);
        (uint256 principal, uint256 owed,,, bool open) = adapter.loan();
        assertEq(principal, 10_000_000 ether);
        assertEq(owed, 10_200_000 ether);
        assertTrue(open);
    }

    function test_self_loan_reverts_without_gusd_inventory() public {
        adapter.seatMatched(500_000_000 ether);
        vm.expectRevert(RoutedCreditAdapter.Inventory.selector);
        adapter.openSelfLoan(10_000_000 ether);
    }
}
