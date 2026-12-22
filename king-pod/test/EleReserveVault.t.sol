// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {EleReserveVault} from "../src/EleReserveVault.sol";

contract EleTok {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    function mint(address to, uint256 a) external { balanceOf[to] += a; }
    function approve(address s, uint256 a) external returns (bool) { allowance[msg.sender][s] = a; return true; }
    function transfer(address to, uint256 a) external returns (bool) { balanceOf[msg.sender] -= a; balanceOf[to] += a; return true; }
    function transferFrom(address f, address t, uint256 a) external returns (bool) {
        allowance[f][msg.sender] -= a; balanceOf[f] -= a; balanceOf[t] += a; return true;
    }
    function decimals() external pure returns (uint8) { return 8; }
    function totalSupply() external pure returns (uint256) { return 0; }
}

contract EleReserveVaultTest is Test {
    function test_seat_lock_stamp_and_no_sell() public {
        EleTok ele = new EleTok();
        address king = address(0xA11CE);
        EleReserveVault v = new EleReserveVault(address(ele), king);
        ele.mint(king, 1_000e8);
        vm.startPrank(king);
        ele.approve(address(v), type(uint256).max);
        v.seat(1_000e8);
        v.spinStamp(address(0xB0B), 400e8);
        vm.expectRevert(EleReserveVault.Locked.selector);
        v.sell(1);
        vm.stopPrank();
        assertEq(v.locked(), 1_000e8);
        assertEq(v.stampSupply(), 400e8);
        assertEq(ele.balanceOf(address(v)), 1_000e8);
        assertEq(v.backingRatioBps(), 25_000);
    }
}
