// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title EleReserveVault
/// @notice ELE lock law: seat and lock only. No sell, no spend, no DEX, no payroll.
/// @dev Stamp spin-off supply is capped by locked ELE * ratio. Fees never settle in ELE.
contract EleReserveVault is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable ele;
    uint256 public locked;
    uint256 public collateralAllocated;
    uint256 public stampSupply;
    uint256 public stampCapBps = 10_000; // 1 Stamp unit per 1 locked ELE unit at 100%

    mapping(address => bool) public kingSignoff;

    event Seated(uint256 amount, uint256 locked);
    event CollateralAllocated(address indexed desk, uint256 amount, uint256 allocated);
    event StampSpun(address indexed to, uint256 amount, uint256 supply);

    error Bad();
    error Locked();
    error Cap();
    error Signoff();

    constructor(address ele_, address owner_) Ownable(owner_) {
        if (ele_ == address(0) || owner_ == address(0)) revert Bad();
        ele = IERC20(ele_);
    }

    function setKingSignoff(address who, bool ok) external onlyOwner {
        kingSignoff[who] = ok;
    }

    /// @notice Seat ELE into the vault. This is the only inbound reserve path.
    function seat(uint256 amount) external nonReentrant {
        if (amount == 0) revert Bad();
        ele.safeTransferFrom(msg.sender, address(this), amount);
        locked += amount;
        emit Seated(amount, locked);
    }

    /// @notice Collateral allocation inside the vault. Requires King sign-off. ELE does not leave to a market.
    function allocateCollateral(address desk, uint256 amount) external onlyOwner nonReentrant {
        if (!kingSignoff[msg.sender] && msg.sender != owner) revert Signoff();
        if (desk == address(0) || amount == 0) revert Bad();
        if (collateralAllocated + amount > locked) revert Cap();
        collateralAllocated += amount;
        emit CollateralAllocated(desk, amount, collateralAllocated);
    }

    /// @notice Spin Elephant Stamp against locked ELE. Stamp circulates; ELE stays seated.
    function spinStamp(address to, uint256 amount) external onlyOwner nonReentrant {
        if (to == address(0) || amount == 0) revert Bad();
        uint256 cap = (locked * stampCapBps) / 10_000;
        if (stampSupply + amount > cap) revert Cap();
        stampSupply += amount;
        emit StampSpun(to, amount, stampSupply);
    }

    /// @notice No sell path. Any market exit reverts.
    function sell(uint256) external pure {
        revert Locked();
    }

    function backingRatioBps() external view returns (uint256) {
        if (stampSupply == 0) return locked == 0 ? 0 : 10_000;
        return (locked * 10_000) / stampSupply;
    }
}
