// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title SovereignCreditEngine
/// @notice Identity A foundation: productive credit from real, redeemable liquidity.
/// @dev Revenue = origination fees + interest spreads. No circular borrow. No fake volume.
///      Collateral accounting is inventory, not cash. Self-loan style paths stay frozen.
contract SovereignCreditEngine is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable asset;
    address public feeSink;

    uint256 public liquidity;
    uint256 public borrowed;
    uint256 public accruedFees;

    uint256 public maxLine;
    uint256 public maxUtilizationBps = 7_000; // 70%
    uint256 public originationFeeBps = 50; // 0.50%
    uint256 public fundingRateBps = 0; // Crown cost of funds; spread = borrowerRate - funding
    uint256 public nextId = 1;

    /// @notice King freeze: circular / self-loan style credit stays closed.
    bool public selfLoanFrozen = true;

    struct Line {
        address borrower;
        uint256 principal;
        uint256 owed;
        uint256 rateBps;
        uint256 openedAt;
        uint256 dueAt;
        bool open;
    }

    mapping(uint256 => Line) public lines;

    event LiquiditySeated(uint256 amount, uint256 liquidity);
    event LiquidityWithdrawn(uint256 amount, uint256 liquidity);
    event FeeSinkSet(address indexed sink);
    event LimitsSet(uint256 maxLine, uint256 maxUtilizationBps, uint256 originationFeeBps, uint256 fundingRateBps);
    event LineOpened(uint256 indexed id, address indexed borrower, uint256 principal, uint256 rateBps, uint256 fee);
    event LineRepaid(uint256 indexed id, uint256 amount, uint256 owed, uint256 spreadToSink);
    event LineClosed(uint256 indexed id);
    event SelfLoanFreezeSet(bool frozen);

    error Bad();
    error Funds();
    error Util();
    error Circular();
    error Frozen();
    error Auth();

    constructor(address asset_, address feeSink_, address owner_) Ownable(owner_) {
        if (asset_ == address(0) || feeSink_ == address(0) || owner_ == address(0)) revert Bad();
        asset = IERC20(asset_);
        feeSink = feeSink_;
    }

    // ─── Liquidity (real and redeemable) ───────────────────────────────────

    /// @notice Seat redeemable inventory from the owner. This is not a mint.
    function seatLiquidity(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0) revert Bad();
        asset.safeTransferFrom(msg.sender, address(this), amount);
        liquidity += amount;
        emit LiquiditySeated(amount, liquidity);
    }

    /// @notice Redeem idle inventory back to the owner. Only unborrowed cash leaves.
    function withdrawLiquidity(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0 || amount > _idle()) revert Funds();
        liquidity -= amount;
        asset.safeTransfer(msg.sender, amount);
        emit LiquidityWithdrawn(amount, liquidity);
    }

    // ─── Policy ────────────────────────────────────────────────────────────

    function setFeeSink(address sink) external onlyOwner {
        if (sink == address(0)) revert Bad();
        feeSink = sink;
        emit FeeSinkSet(sink);
    }

    function setLimits(uint256 maxLine_, uint256 maxUtilizationBps_, uint256 originationFeeBps_, uint256 fundingRateBps_)
        external
        onlyOwner
    {
        if (maxUtilizationBps_ > 10_000 || originationFeeBps_ > 1_000 || fundingRateBps_ > 5_000) revert Bad();
        maxLine = maxLine_;
        maxUtilizationBps = maxUtilizationBps_;
        originationFeeBps = originationFeeBps_;
        fundingRateBps = fundingRateBps_;
        emit LimitsSet(maxLine_, maxUtilizationBps_, originationFeeBps_, fundingRateBps_);
    }

    /// @notice Self-loan / circular credit freeze. Default true. King may re-freeze anytime.
    function setSelfLoanFrozen(bool frozen) external onlyOwner {
        selfLoanFrozen = frozen;
        emit SelfLoanFreezeSet(frozen);
    }

    // ─── Credit ────────────────────────────────────────────────────────────

    /// @notice Open a credit line to an external borrower. Origination fee → feeSink.
    /// @dev Rejects circular counterparties. Requires utilization headroom and idle cash.
    function openLine(address borrower, uint256 principal, uint256 rateBps, uint256 term)
        external
        onlyOwner
        nonReentrant
        returns (uint256 id)
    {
        if (borrower == address(0) || principal == 0 || term == 0) revert Bad();
        if (maxLine != 0 && principal > maxLine) revert Bad();
        if (rateBps < fundingRateBps) revert Bad();
        _rejectCircular(borrower);

        uint256 fee = (principal * originationFeeBps) / 10_000;
        uint256 totalOut = principal + fee;
        if (totalOut > _idle()) revert Funds();
        if (_utilizationAfter(principal) > maxUtilizationBps) revert Util();

        liquidity -= totalOut;
        borrowed += principal;

        id = nextId++;
        lines[id] = Line({
            borrower: borrower,
            principal: principal,
            owed: principal + (principal * rateBps) / 10_000,
            rateBps: rateBps,
            openedAt: block.timestamp,
            dueAt: block.timestamp + term,
            open: true
        });

        if (fee > 0) {
            accruedFees += fee;
            asset.safeTransfer(feeSink, fee);
        }
        asset.safeTransfer(borrower, principal);
        emit LineOpened(id, borrower, principal, rateBps, fee);
    }

    /// @notice Repay a line. Interest above funding rate is spread → feeSink; principal rebuilds liquidity.
    function repay(uint256 id, uint256 amount) external nonReentrant {
        Line storage L = lines[id];
        if (!L.open || amount == 0) revert Bad();
        if (msg.sender != L.borrower && msg.sender != owner) revert Auth();
        if (amount > L.owed) amount = L.owed;

        asset.safeTransferFrom(msg.sender, address(this), amount);

        // Interest first: owed = principal + interest at open.
        uint256 interestLeft = L.owed > L.principal ? L.owed - L.principal : 0;
        uint256 interestPay = amount > interestLeft ? interestLeft : amount;
        uint256 principalPay = amount - interestPay;

        uint256 spread;
        if (interestPay > 0 && L.rateBps > fundingRateBps) {
            // Pro-rate spread share of interest: (rate - funding) / rate.
            spread = (interestPay * (L.rateBps - fundingRateBps)) / L.rateBps;
            if (spread > 0) {
                accruedFees += spread;
                asset.safeTransfer(feeSink, spread);
            }
        }

        liquidity += amount - spread;
        if (principalPay > 0) {
            if (principalPay > borrowed) borrowed = 0;
            else borrowed -= principalPay;
            // Keep principal tracker consistent for interestLeft on later pays.
            if (principalPay >= L.principal) L.principal = 0;
            else L.principal -= principalPay;
        }

        L.owed -= amount;
        emit LineRepaid(id, amount, L.owed, spread);
        if (L.owed == 0) {
            L.open = false;
            emit LineClosed(id);
        }
    }

    // ─── Views ─────────────────────────────────────────────────────────────

    function idle() external view returns (uint256) {
        return _idle();
    }

    function utilizationBps() external view returns (uint256) {
        if (liquidity + borrowed == 0) return 0;
        return (borrowed * 10_000) / (liquidity + borrowed);
    }

    function _idle() internal view returns (uint256) {
        uint256 bal = asset.balanceOf(address(this));
        return bal < liquidity ? bal : liquidity;
    }

    function _utilizationAfter(uint256 addPrincipal) internal view returns (uint256) {
        uint256 newBorrowed = borrowed + addPrincipal;
        uint256 book = liquidity + borrowed; // before openLine deducts
        if (book == 0) return 10_000;
        // After open: liquidity shrinks by principal+fee, borrowed grows by principal.
        // Approximate util on principal against current book.
        return (newBorrowed * 10_000) / book;
    }

    function _rejectCircular(address borrower) internal view {
        if (borrower == address(this) || borrower == feeSink) revert Circular();
        if (borrower == owner) {
            if (selfLoanFrozen) revert Frozen();
            revert Circular();
        }
    }
}
