// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";
import {YkgvRegistry} from "./YkgvRegistry.sol";

interface IAdjustLoan {
    function microRateBps() external view returns (uint256);
    function sovereignRateBps() external view returns (uint256);
    function enterpriseRateBps() external view returns (uint256);
}

/// @title KengsLoanEngine
/// @notice Fixed-rate loans. Principal returns to treasury. Missed payments pause. No land or sovereignty seizure.
contract KengsLoanEngine is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    enum Kind {
        Micro,
        Sovereign,
        Enterprise
    }

    IERC20 public immutable eusd;
    IERC20 public immutable gusd;
    YkgvRegistry public immutable ykgv;
    IAdjustLoan public adjust;
    address public treasury;
    address public grantPool;
    address public coldBuffer;

    uint256 public nextId = 1;

    struct Loan {
        address borrower;
        Kind kind;
        address asset;
        uint256 principal;
        uint256 owed;
        uint256 rateBps;
        uint256 openedAt;
        uint256 term;
        uint256 paid;
        uint256 missed;
        uint256 lastDue;
        bool paused;
        bool open;
    }

    mapping(uint256 => Loan) public loans;

    event LoanOpened(uint256 indexed id, address indexed borrower, Kind kind, uint256 principal, uint256 rateBps);
    event LoanPaid(uint256 indexed id, uint256 amt, uint256 owed);
    event LoanPaused(uint256 indexed id);
    event LoanClosed(uint256 indexed id);
    event AdjustSet(address indexed adjust);

    error Bad();
    error Auth();
    error Funds();
    error Score();
    error Paused();

    constructor(
        address eusd_,
        address gusd_,
        address ykgv_,
        address treasury_,
        address grantPool_,
        address coldBuffer_,
        address owner_
    ) Ownable(owner_) {
        eusd = IERC20(eusd_);
        gusd = IERC20(gusd_);
        ykgv = YkgvRegistry(ykgv_);
        treasury = treasury_;
        grantPool = grantPool_;
        coldBuffer = coldBuffer_;
    }

    function setAdjust(address a) external onlyOwner {
        adjust = IAdjustLoan(a);
        emit AdjustSet(a);
    }

    function setSinks(address treasury_, address grantPool_, address coldBuffer_) external onlyOwner {
        treasury = treasury_;
        grantPool = grantPool_;
        coldBuffer = coldBuffer_;
    }

    function openMicro(uint256 principal) external nonReentrant returns (uint256 id) {
        if (principal < 500 ether || principal > 10_000 ether) revert Bad();
        if (ykgv.score(msg.sender) == 0) revert Score();
        uint256 rate = address(adjust) == address(0) ? 0 : adjust.microRateBps();
        id = _open(msg.sender, Kind.Micro, address(eusd), principal, rate, 365 days);
    }

    function openSovereign(uint256 principal, uint256 term) external nonReentrant returns (uint256 id) {
        if (principal < 10_000_000 ether || principal > 10_000_000_000 ether) revert Bad();
        if (term < 5 * 365 days || term > 20 * 365 days) revert Bad();
        uint256 rate = address(adjust) == address(0) ? 200 : adjust.sovereignRateBps();
        id = _open(msg.sender, Kind.Sovereign, address(gusd), principal, rate, term);
    }

    function openEnterprise(uint256 principal, uint256 term, bool payGusd) external nonReentrant returns (uint256 id) {
        if (principal < 50_000 ether || principal > 50_000_000 ether) revert Bad();
        if (term < 365 days || term > 5 * 365 days) revert Bad();
        if (ykgv.score(msg.sender) == 0) revert Score();
        uint256 rate = address(adjust) == address(0) ? 500 : adjust.enterpriseRateBps();
        id = _open(msg.sender, Kind.Enterprise, payGusd ? address(gusd) : address(eusd), principal, rate, term);
    }

    function repay(uint256 id, uint256 amt) external nonReentrant {
        Loan storage L = loans[id];
        if (!L.open || amt == 0) revert Bad();
        if (msg.sender != L.borrower && msg.sender != owner) revert Auth();
        if (amt > L.owed) amt = L.owed;
        IERC20(L.asset).safeTransferFrom(msg.sender, address(this), amt);
        L.owed -= amt;
        L.paid += amt;
        L.lastDue = block.timestamp;
        if (L.paused && L.missed < 3) L.paused = false;

        if (L.kind == Kind.Enterprise) {
            uint256 cut = amt / 20; // 5% funds grant pool + cold buffer
            uint256 half = cut / 2;
            IERC20(L.asset).safeTransfer(grantPool, half);
            IERC20(L.asset).safeTransfer(coldBuffer, cut - half);
            IERC20(L.asset).safeTransfer(treasury, amt - cut);
        } else {
            IERC20(L.asset).safeTransfer(treasury, amt);
        }
        emit LoanPaid(id, amt, L.owed);
        if (L.owed == 0) {
            L.open = false;
            emit LoanClosed(id);
        }
    }

    /// @notice Mark a missed installment. Three misses pause the loan. No seizure.
    function markMiss(uint256 id) external onlyOwner {
        Loan storage L = loans[id];
        if (!L.open) revert Bad();
        L.missed += 1;
        if (L.missed >= 3) {
            L.paused = true;
            emit LoanPaused(id);
        }
    }

    function loanRate(uint256 id) external view returns (uint256) {
        return loans[id].rateBps;
    }

    function loanPaused(uint256 id) external view returns (bool) {
        return loans[id].paused;
    }

    function reviewUnpause(uint256 id) external onlyOwner {
        Loan storage L = loans[id];
        if (!L.open) revert Bad();
        L.paused = false;
        L.missed = 0;
    }

    function _open(address borrower, Kind kind, address asset, uint256 principal, uint256 rateBps, uint256 term)
        internal
        returns (uint256 id)
    {
        IERC20 token = IERC20(asset);
        if (token.balanceOf(address(this)) < principal) revert Funds();
        id = nextId++;
        uint256 interest = (principal * rateBps) / 10_000;
        loans[id] = Loan({
            borrower: borrower,
            kind: kind,
            asset: asset,
            principal: principal,
            owed: principal + interest,
            rateBps: rateBps,
            openedAt: block.timestamp,
            term: term,
            paid: 0,
            missed: 0,
            lastDue: block.timestamp,
            paused: false,
            open: true
        });
        token.safeTransfer(borrower, principal);
        emit LoanOpened(id, borrower, kind, principal, rateBps);
    }
}
