// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";
import {CrownDualOracle} from "./CrownDualOracle.sol";

interface IYkgv {
    function score(address who) external view returns (uint256);
}

/// @title SovereignCreditEngineV2
/// @notice $200M capacity ceiling. Code or human borrowers. Collateralized draws. Self-loan frozen.
/// @dev Capacity is a risk parameter, not cash. Liquidity is separately seated USDC.
contract SovereignCreditEngineV2 is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    uint256 public constant CAPACITY = 200_000_000e6; // $200M USDC units — ceiling, not reserves

    IERC20 public immutable usdc;
    CrownDualOracle public immutable oracle;
    IYkgv public immutable ykgv;
    address public feeSink;

    uint256 public liquidity; // seated redeemable USDC
    uint256 public borrowed;
    uint256 public accruedFees;
    uint256 public capacityUsed;

    uint256 public originationFeeBps = 50;
    bool public selfLoanFrozen = true;
    bool public paused;
    bool public drawsArmed; // false until pause/migrate proven

    mapping(address => bool) public agent;
    mapping(address => uint256) public ltvBps; // collateral -> LTV
    mapping(address => uint256) public collateralCap;
    mapping(address => bool) public rehypothecation; // gUSD forced false
    mapping(address => uint256) public rateBps; // borrower tier rate

    struct Position {
        address collateral;
        uint256 collAmt;
        uint256 principal;
        uint256 owed;
        uint256 rateBps;
        bool open;
    }

    mapping(address => Position) public positions;

    event CapacityNoted(uint256 capacity, uint256 liquidity, uint256 borrowed);
    event LiquiditySeated(uint256 amount, uint256 liquidity);
    event AgentSet(address indexed who, bool ok);
    event CollateralSet(address indexed token, uint256 ltvBps, uint256 cap, bool rehyp);
    event RateSet(address indexed who, uint256 rateBps);
    event PausedSet(bool paused);
    event DrawsArmed(bool armed);
    event Drawn(address indexed borrower, address collateral, uint256 collAmt, uint256 principal, uint256 fee);
    event Repaid(address indexed borrower, uint256 amount, uint256 spread);
    event Migrated(address indexed fromEngine, uint256 amount);

    error Bad();
    error Funds();
    error Frozen();
    error Circular();
    error Pause();
    error Unarmed();
    error Elig();
    error Ltv();
    error Cap();
    error Auth();

    constructor(address usdc_, address oracle_, address ykgv_, address feeSink_, address owner_) Ownable(owner_) {
        if (usdc_ == address(0) || oracle_ == address(0) || feeSink_ == address(0)) revert Bad();
        usdc = IERC20(usdc_);
        oracle = CrownDualOracle(oracle_);
        ykgv = IYkgv(ykgv_);
        feeSink = feeSink_;
    }

    function noteCapacity() external view returns (uint256 capacity, uint256 cash, uint256 drawn, uint256 freeCapacity) {
        capacity = CAPACITY;
        cash = liquidity;
        drawn = borrowed;
        freeCapacity = CAPACITY > capacityUsed ? CAPACITY - capacityUsed : 0;
    }

    function seatLiquidity(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0) revert Bad();
        usdc.safeTransferFrom(msg.sender, address(this), amount);
        liquidity += amount;
        emit LiquiditySeated(amount, liquidity);
    }

    function setAgent(address who, bool ok) external onlyOwner {
        agent[who] = ok;
        emit AgentSet(who, ok);
    }

    function setCollateral(address token, uint256 ltv, uint256 cap, bool rehyp) external onlyOwner {
        if (token == address(0) || ltv > 8_000) revert Bad();
        ltvBps[token] = ltv;
        collateralCap[token] = cap;
        rehypothecation[token] = rehyp;
        emit CollateralSet(token, ltv, cap, rehyp);
    }

    function setRate(address who, uint256 bps) external onlyOwner {
        if (bps > 2_000) revert Bad();
        rateBps[who] = bps;
        emit RateSet(who, bps);
    }

    function setPaused(bool p) external onlyOwner {
        paused = p;
        emit PausedSet(p);
    }

    function setDrawsArmed(bool armed) external onlyOwner {
        drawsArmed = armed;
        emit DrawsArmed(armed);
    }

    function setSelfLoanFrozen(bool frozen) external onlyOwner {
        selfLoanFrozen = frozen;
    }

    /// @notice Code-discovery draw. Caller posts collateral and receives USDC if terms clear.
    function draw(address collateral, uint256 collAmt, uint256 principal) external nonReentrant returns (uint256 fee) {
        if (paused) revert Pause();
        if (!drawsArmed) revert Unarmed();
        if (principal == 0 || collAmt == 0) revert Bad();
        _rejectCircular(msg.sender);
        if (!_eligible(msg.sender)) revert Elig();

        uint256 ltv = ltvBps[collateral];
        if (ltv == 0) revert Bad();
        if (collateralCap[collateral] != 0 && collAmt > collateralCap[collateral]) revert Cap();
        if (capacityUsed + principal > CAPACITY) revert Cap();

        uint256 usd = oracle.usdValue(collateral, collAmt);
        if (!oracle.reserveProven()) revert Elig();
        uint256 maxBorrow = (usd * ltv) / 10_000;
        if (principal > maxBorrow) revert Ltv();

        fee = (principal * originationFeeBps) / 10_000;
        if (principal + fee > liquidity) revert Funds();
        if (usdc.balanceOf(address(this)) < principal + fee) revert Funds();

        IERC20(collateral).safeTransferFrom(msg.sender, address(this), collAmt);

        uint256 r = rateBps[msg.sender];
        liquidity -= (principal + fee);
        borrowed += principal;
        capacityUsed += principal;
        accruedFees += fee;

        positions[msg.sender] = Position({
            collateral: collateral,
            collAmt: collAmt,
            principal: principal,
            owed: principal + (principal * r) / 10_000,
            rateBps: r,
            open: true
        });

        if (fee > 0) usdc.safeTransfer(feeSink, fee);
        usdc.safeTransfer(msg.sender, principal);
        emit Drawn(msg.sender, collateral, collAmt, principal, fee);
        emit CapacityNoted(CAPACITY, liquidity, borrowed);
    }

    function repay(uint256 amount) external nonReentrant {
        Position storage P = positions[msg.sender];
        if (!P.open || amount == 0) revert Bad();
        if (amount > P.owed) amount = P.owed;
        usdc.safeTransferFrom(msg.sender, address(this), amount);

        uint256 interestLeft = P.owed > P.principal ? P.owed - P.principal : 0;
        uint256 interestPay = amount > interestLeft ? interestLeft : amount;
        uint256 principalPay = amount - interestPay;
        uint256 spread = interestPay; // treasury-first: all interest is Crown revenue
        if (spread > 0) {
            accruedFees += spread;
            usdc.safeTransfer(feeSink, spread);
        }
        liquidity += amount - spread;
        if (principalPay > 0) {
            borrowed = principalPay > borrowed ? 0 : borrowed - principalPay;
            capacityUsed = principalPay > capacityUsed ? 0 : capacityUsed - principalPay;
            P.principal -= principalPay;
        }
        P.owed -= amount;
        emit Repaid(msg.sender, amount, spread);
        if (P.owed == 0) {
            uint256 back = P.collAmt;
            address coll = P.collateral;
            P.open = false;
            P.collAmt = 0;
            IERC20(coll).safeTransfer(msg.sender, back);
        }
    }

    /// @notice Pull idle USDC from a prior engine after King withdraws it there. No token mint.
    function migrateSeat(uint256 amount) external onlyOwner nonReentrant {
        if (amount == 0) revert Bad();
        usdc.safeTransferFrom(msg.sender, address(this), amount);
        liquidity += amount;
        emit Migrated(msg.sender, amount);
        emit LiquiditySeated(amount, liquidity);
    }

    function _eligible(address who) internal view returns (bool) {
        if (agent[who]) return true;
        if (ykgv.score(who) > 0) return true;
        return false;
    }

    function _rejectCircular(address who) internal view {
        if (who == address(this) || who == feeSink || who == owner) {
            if (selfLoanFrozen) revert Frozen();
            revert Circular();
        }
    }
}
