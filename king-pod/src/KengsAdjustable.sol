// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

/// @title KengsAdjustable
/// @notice Three-year review cycle. Grant size follows cost-of-living index. New-loan rates may move 1 point.
contract KengsAdjustable is Ownable {
    uint256 public constant CYCLE = 3 * 365 days;
    uint256 public cycleStart;
    uint256 public cpiBps = 10_000; // 100.00%
    uint256 public microRateBps = 0;
    uint256 public sovereignRateBps = 200;
    uint256 public enterpriseRateBps = 500;
    bytes32 public navRoot;

    event CpiSet(uint256 cpiBps, uint256 at);
    event RatesSet(uint256 micro, uint256 sovereign, uint256 enterprise);
    event NavSet(bytes32 navRoot);
    event CycleRolled(uint256 cycleStart);

    error Cycle();
    error Rate();

    constructor(address owner_) Ownable(owner_) {
        cycleStart = block.timestamp;
    }

    function scaleGrant(uint256 base) external view returns (uint256) {
        return (base * cpiBps) / 10_000;
    }

    function setCpi(uint256 nextBps) external onlyOwner {
        if (nextBps == 0) revert Rate();
        cpiBps = nextBps;
        emit CpiSet(nextBps, block.timestamp);
    }

    /// @notice Move each new-loan rate by at most 100 bps. Existing loans keep their stored rate.
    function setRates(uint256 micro, uint256 sovereign, uint256 enterprise) external onlyOwner {
        _step(microRateBps, micro);
        _step(sovereignRateBps, sovereign);
        _step(enterpriseRateBps, enterprise);
        microRateBps = micro;
        sovereignRateBps = sovereign;
        enterpriseRateBps = enterprise;
        emit RatesSet(micro, sovereign, enterprise);
    }

    function setNav(bytes32 root) external onlyOwner {
        navRoot = root;
        emit NavSet(root);
    }

    function rollCycle() external onlyOwner {
        if (block.timestamp < cycleStart + CYCLE) revert Cycle();
        cycleStart = block.timestamp;
        emit CycleRolled(cycleStart);
    }

    function _step(uint256 prev, uint256 next) internal pure {
        uint256 diff = next > prev ? next - prev : prev - next;
        if (diff > 100) revert Rate();
    }
}
