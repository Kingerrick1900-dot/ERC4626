// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

/// @title CrownTermsBook
/// @notice Machine-readable borrower terms for agents, DAO treasuries, and solvers.
contract CrownTermsBook is Ownable {
    uint256 public constant CAPACITY = 200_000_000e6;

    string public termsUri;
    bytes32 public termsHash;
    address public creditEngine;
    address public passport;
    address public solverGate;
    address public oracle;
    address public redemptionPool;

    uint256 public rateSovereignBps = 0;
    uint256 public rateStandardBps = 200;
    uint256 public rateEnterpriseBps = 500;
    uint256 public ltvCbbtcBps = 6_000;
    uint256 public ltvWethBps = 6_000;
    uint256 public ltvGusdBps = 2_000;

    event TermsPublished(bytes32 indexed termsHash, string uri);
    event RailsSet(address credit, address passport, address solver, address oracle, address pool);

    error Bad();

    constructor(address owner_) Ownable(owner_) {}

    function setRails(address credit, address passport_, address solver, address oracle_, address pool)
        external
        onlyOwner
    {
        creditEngine = credit;
        passport = passport_;
        solverGate = solver;
        oracle = oracle_;
        redemptionPool = pool;
        emit RailsSet(credit, passport_, solver, oracle_, pool);
    }

    function publish(string calldata uri, bytes32 hash) external onlyOwner {
        if (hash == bytes32(0)) revert Bad();
        termsUri = uri;
        termsHash = hash;
        emit TermsPublished(hash, uri);
    }

    function terms()
        external
        view
        returns (
            uint256 capacity,
            uint256 rate0,
            uint256 rate2,
            uint256 rate5,
            uint256 ltvBtc,
            uint256 ltvEth,
            uint256 ltvGusd,
            address credit,
            address passport_,
            address solver,
            bytes32 hash
        )
    {
        return (
            CAPACITY,
            rateSovereignBps,
            rateStandardBps,
            rateEnterpriseBps,
            ltvCbbtcBps,
            ltvWethBps,
            ltvGusdBps,
            creditEngine,
            passport,
            solverGate,
            termsHash
        );
    }
}
