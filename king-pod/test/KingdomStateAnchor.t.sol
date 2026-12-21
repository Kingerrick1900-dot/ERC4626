// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {KingdomStateAnchor} from "../src/KingdomStateAnchor.sol";

contract KingdomStateAnchorTest is Test {
    function test_anyone_can_anchor_and_verify() public {
        KingdomStateAnchor a = new KingdomStateAnchor();
        bytes32 root = keccak256("state");
        bytes32 rec = keccak256("receipt");
        a.anchor(root, rec, 7);
        assertTrue(a.verify(root, rec, 7));
        assertFalse(a.verify(root, rec, 8));
        assertEq(a.latestRoot(), root);
    }
}
