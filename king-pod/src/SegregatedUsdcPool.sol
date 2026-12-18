// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title SegregatedUsdcPool
/// @notice Redemption Law: USDC is never spent. Separate ledger. 1:1 redeem. Deposit cap. Circuit breaker.
contract SegregatedUsdcPool is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable usdc;
    uint256 public depositCap;
    uint256 public totalDeposits;
    bool public breaker; // true = deposits halted; redemptions stay open

    mapping(address => uint256) public credit; // 1:1 USDC units

    event Deposited(address indexed who, uint256 amount, uint256 total);
    event Redeemed(address indexed who, uint256 amount, uint256 total);
    event CapSet(uint256 cap);
    event BreakerSet(bool on);

    error Bad();
    error Cap();
    error Halt();
    error Funds();
    error Law();

    constructor(address usdc_, uint256 depositCap_, address owner_) Ownable(owner_) {
        if (usdc_ == address(0) || owner_ == address(0)) revert Bad();
        usdc = IERC20(usdc_);
        depositCap = depositCap_;
    }

    function setCap(uint256 cap) external onlyOwner {
        depositCap = cap;
        emit CapSet(cap);
    }

    function setBreaker(bool on) external onlyOwner {
        breaker = on;
        emit BreakerSet(on);
    }

    function deposit(uint256 amount) external nonReentrant {
        if (breaker) revert Halt();
        if (amount == 0) revert Bad();
        if (totalDeposits + amount > depositCap) revert Cap();
        usdc.safeTransferFrom(msg.sender, address(this), amount);
        credit[msg.sender] += amount;
        totalDeposits += amount;
        emit Deposited(msg.sender, amount, totalDeposits);
    }

    function redeem(uint256 amount) external nonReentrant {
        if (amount == 0 || credit[msg.sender] < amount) revert Funds();
        credit[msg.sender] -= amount;
        totalDeposits -= amount;
        usdc.safeTransfer(msg.sender, amount);
        emit Redeemed(msg.sender, amount, totalDeposits);
    }

    /// @notice Observable depth. Must equal USDC balance — law check.
    function depth() public view returns (uint256) {
        return usdc.balanceOf(address(this));
    }

    function lawHolds() public view returns (bool) {
        return depth() >= totalDeposits;
    }

    /// @notice USDC cannot leave except via redeem. Owner has no spend path.
    function coverageBps() external view returns (uint256) {
        if (totalDeposits == 0) return 10_000;
        return (depth() * 10_000) / totalDeposits;
    }
}
