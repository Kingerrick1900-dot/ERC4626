// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

/// @title YkgvRegistry
/// @notice Reputation collateral score for micro and enterprise credit. Not land. Not house.
contract YkgvRegistry is Ownable {
    mapping(address => uint256) public score;
    mapping(address => bool) public attestor;

    event ScoreSet(address indexed who, uint256 score);
    event AttestorSet(address indexed who, bool ok);

    error Auth();

    constructor(address owner_) Ownable(owner_) {
        attestor[owner_] = true;
    }

    function setAttestor(address a, bool ok) external onlyOwner {
        attestor[a] = ok;
        emit AttestorSet(a, ok);
    }

    function setScore(address who, uint256 s) external {
        if (msg.sender != owner && !attestor[msg.sender]) revert Auth();
        score[who] = s;
        emit ScoreSet(who, s);
    }
}
