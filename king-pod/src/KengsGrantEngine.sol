// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";
import {KengsCoin} from "./KengsCoin.sol";

interface IAdjust {
    function scaleGrant(uint256 base) external view returns (uint256);
}

/// @title KengsGrantEngine
/// @notice Grants from funded inventory. Tiers, staged payouts, need proof, 90-day limit, spend allowlist.
contract KengsGrantEngine is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    enum Tier {
        None,
        Family,
        Individual,
        Government,
        Institution
    }

    enum Category {
        Rent,
        Groceries,
        Gas,
        Utilities,
        School,
        Clothes,
        CarRepair,
        Medical,
        BusinessSupplies,
        Gambling,
        Drugs,
        Weapons,
        Illegal
    }

    KengsCoin public immutable keng;
    IAdjust public adjust;

    uint256 public constant DAY = 1 days;
    uint256 public constant COOLDOWN = 90 days;

    uint256 public familyNow = 25_000 ether;
    uint256 public familyLater = 25_000 ether;
    uint256 public familyFinal = 50_000 ether;
    uint256 public individualNow = 10_000 ether;
    uint256 public individualLater = 15_000 ether;

    uint256 public familyPool;
    uint256 public govPool;
    uint256 public instPool;
    uint256 public individualPool;

    mapping(address => bool) public merchant;
    mapping(address => uint256) public lastGrantAt;
    mapping(bytes32 => bool) public needUsed;

    struct Grant {
        Tier tier;
        uint256 openedAt;
        uint256 paid;
        uint256 stage;
        bool housingProof;
        bool open;
    }

    mapping(address => Grant) public grants;

    event TrancheOpened(uint256 amount, uint256 familyPool, uint256 govPool, uint256 instPool);
    event GrantOpened(address indexed who, Tier tier, uint256 paid);
    event GrantStage(address indexed who, uint256 stage, uint256 paid);
    event Spent(address indexed who, address indexed merchant, uint8 category, uint256 amt);
    event MerchantSet(address indexed merchant, bool ok);
    event AdjustSet(address indexed adjust);

    error Auth();
    error Bad();
    error Cool();
    error Need();
    error Pool();
    error Blocked();
    error Merchant();

    constructor(address keng_, address owner_) Ownable(owner_) {
        keng = KengsCoin(keng_);
    }

    function setAdjust(address a) external onlyOwner {
        adjust = IAdjust(a);
        emit AdjustSet(a);
    }

    function setMerchant(address m, bool ok) external onlyOwner {
        merchant[m] = ok;
        emit MerchantSet(m, ok);
    }

    /// @notice Open grant budgets from an unlocked tranche amount. 1% families, 2% governments, 2% institutions.
    function openTranche(uint256 amount) external onlyOwner {
        if (amount == 0) revert Bad();
        familyPool += amount / 100;
        govPool += (amount * 2) / 100;
        instPool += (amount * 2) / 100;
        individualPool += amount / 100;
        emit TrancheOpened(amount, familyPool, govPool, instPool);
    }

    function fund(uint256 amt) external {
        // KengsCoin is minted by owner into this engine as grant inventory.
        if (msg.sender != owner) revert Auth();
        keng.mint(address(this), amt);
    }

    function openFamily(bytes32 needProof) external nonReentrant {
        _need(needProof);
        _cooldown(msg.sender);
        uint256 pay = _scale(familyNow);
        _take(familyPool, pay);
        familyPool -= pay;
        _pay(msg.sender, pay);
        grants[msg.sender] = Grant(Tier.Family, block.timestamp, pay, 1, false, true);
        lastGrantAt[msg.sender] = block.timestamp;
        emit GrantOpened(msg.sender, Tier.Family, pay);
    }

    function openIndividual(bytes32 needProof) external nonReentrant {
        _need(needProof);
        _cooldown(msg.sender);
        uint256 pay = _scale(individualNow);
        if (individualPool < pay) revert Pool();
        individualPool -= pay;
        _pay(msg.sender, pay);
        grants[msg.sender] = Grant(Tier.Individual, block.timestamp, pay, 1, false, true);
        lastGrantAt[msg.sender] = block.timestamp;
        emit GrantOpened(msg.sender, Tier.Individual, pay);
    }

    function openPublic(address to, Tier tier, uint256 amount, bytes32 needProof) external onlyOwner nonReentrant {
        if (tier != Tier.Government && tier != Tier.Institution) revert Bad();
        if (to == address(0) || amount == 0) revert Bad();
        _need(needProof);
        uint256 pay = _scale(amount);
        if (tier == Tier.Government) {
            if (govPool < pay) revert Pool();
            govPool -= pay;
        } else {
            if (instPool < pay) revert Pool();
            instPool -= pay;
        }
        _pay(to, pay);
        grants[to] = Grant(tier, block.timestamp, pay, 3, true, false);
        lastGrantAt[to] = block.timestamp;
        emit GrantOpened(to, tier, pay);
    }

    function claimNext(bool housingProof) external nonReentrant {
        Grant storage g = grants[msg.sender];
        if (!g.open) revert Bad();
        if (g.tier == Tier.Family) {
            if (g.stage == 1) {
                if (block.timestamp < g.openedAt + COOLDOWN) revert Cool();
                uint256 pay = _scale(familyLater);
                if (familyPool < pay) revert Pool();
                familyPool -= pay;
                g.stage = 2;
                g.paid += pay;
                _pay(msg.sender, pay);
                emit GrantStage(msg.sender, 2, pay);
                return;
            }
            if (g.stage == 2) {
                if (!housingProof) revert Bad();
                uint256 pay = _scale(familyFinal);
                if (familyPool < pay) revert Pool();
                familyPool -= pay;
                g.stage = 3;
                g.paid += pay;
                g.housingProof = true;
                g.open = false;
                _pay(msg.sender, pay);
                emit GrantStage(msg.sender, 3, pay);
                return;
            }
            revert Bad();
        }
        if (g.tier == Tier.Individual) {
            if (g.stage != 1) revert Bad();
            if (block.timestamp < g.openedAt + COOLDOWN) revert Cool();
            uint256 pay = _scale(individualLater);
            if (individualPool < pay) revert Pool();
            individualPool -= pay;
            g.stage = 2;
            g.paid += pay;
            g.open = false;
            _pay(msg.sender, pay);
            emit GrantStage(msg.sender, 2, pay);
            return;
        }
        revert Bad();
    }

    /// @notice Programmable spend. Allowed categories only, allowlisted merchants only.
    function spend(address to, uint256 amt, Category cat) external nonReentrant {
        if (!merchant[to]) revert Merchant();
        if (uint8(cat) >= uint8(Category.Gambling)) revert Blocked();
        keng.transferFrom(msg.sender, to, amt);
        emit Spent(msg.sender, to, uint8(cat), amt);
    }

    function _scale(uint256 base) internal view returns (uint256) {
        if (address(adjust) == address(0)) return base;
        return adjust.scaleGrant(base);
    }

    function _need(bytes32 proof) internal {
        if (proof == bytes32(0) || needUsed[proof]) revert Need();
        needUsed[proof] = true;
    }

    function _cooldown(address who) internal view {
        if (grants[who].open) revert Cool();
        if (lastGrantAt[who] != 0 && block.timestamp < lastGrantAt[who] + COOLDOWN) revert Cool();
    }

    function _take(uint256 pool, uint256 pay) internal pure {
        if (pool < pay) revert Pool();
    }

    function _pay(address to, uint256 amt) internal {
        if (keng.balanceOf(address(this)) < amt) revert Pool();
        keng.transfer(to, amt);
    }
}
