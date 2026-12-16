// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title RoutedCreditAdapter
/// @notice Seats one eUSD pile as the matched book. 30% stays cold. Active eUSD is accounting, not USDC.
/// @dev gUSD self-loan pays KingVault only from gUSD inventory seated on this adapter.
contract RoutedCreditAdapter is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable eusd;
    IERC20 public immutable gusd;
    address public immutable kingVault;

    uint256 public matchedEusd;
    uint256 public coldEusd;
    uint256 public activeEusd;
    uint256 public gusdInventory;

    struct SelfLoan {
        uint256 principal;
        uint256 owed;
        uint256 openedAt;
        uint256 dueAt;
        bool open;
    }

    SelfLoan public loan;

    event Seated(uint256 amount, uint256 cold, uint256 active);
    event GusdSeated(uint256 amount, uint256 inventory);
    event SelfLoanOpened(uint256 principal, uint256 owed, uint256 dueAt);
    event SelfLoanRepaid(uint256 amount, uint256 owed);

    error Bad();
    error Inventory();
    error Open();

    constructor(address eusd_, address gusd_, address kingVault_, address owner_) Ownable(owner_) {
        eusd = IERC20(eusd_);
        gusd = IERC20(gusd_);
        kingVault = kingVault_;
    }

    /// @notice Pull eUSD from the owner and split 30% cold / 70% active. One pile.
    function seatMatched(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0) revert Bad();
        eusd.safeTransferFrom(msg.sender, address(this), amount);
        matchedEusd += amount;
        uint256 cold = (amount * 30) / 100;
        coldEusd += cold;
        activeEusd += amount - cold;
        emit Seated(amount, coldEusd, activeEusd);
    }

    function seatGusd(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0) revert Bad();
        gusd.safeTransferFrom(msg.sender, address(this), amount);
        gusdInventory += amount;
        emit GusdSeated(amount, gusdInventory);
    }

    /// @notice Kingdom self-loan: 2% fixed, 90 days, paid in seated gUSD.
    function openSelfLoan(uint256 principal) external onlyOwner nonReentrant {
        if (loan.open) revert Open();
        if (principal == 0 || principal > activeEusd) revert Bad();
        if (gusdInventory < principal || gusd.balanceOf(address(this)) < principal) revert Inventory();
        gusdInventory -= principal;
        uint256 interest = (principal * 200) / 10_000;
        loan = SelfLoan(principal, principal + interest, block.timestamp, block.timestamp + 90 days, true);
        gusd.safeTransfer(kingVault, principal);
        emit SelfLoanOpened(principal, loan.owed, loan.dueAt);
    }

    function repaySelfLoan(uint256 amount) external nonReentrant {
        if (!loan.open || amount == 0) revert Bad();
        if (amount > loan.owed) amount = loan.owed;
        gusd.safeTransferFrom(msg.sender, address(this), amount);
        gusdInventory += amount;
        loan.owed -= amount;
        emit SelfLoanRepaid(amount, loan.owed);
        if (loan.owed == 0) loan.open = false;
    }
}
