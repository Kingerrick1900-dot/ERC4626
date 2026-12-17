// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title DeskPnLLedger
/// @notice Identity B arm: record only realized profits from identifiable market activity.
/// @dev Tokens must move into the ledger. No synthetic volume, no circular treasury marks.
contract DeskPnLLedger is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    address public treasury;
    address public operator;

    enum Source {
        LendingSpread,
        Origination,
        SwapFee,
        LiquidityMgmt,
        Arbitrage,
        Liquidation,
        Solver,
        OtherHonest
    }

    struct Entry {
        Source source;
        address asset;
        uint256 amount;
        bytes32 venue; // e.g. keccak256("morpho"), keccak256("uni-v3")
        bytes32 note; // short research tag, not marketing
        uint256 at;
        address postedBy;
    }

    uint256 public nextId = 1;
    mapping(uint256 => Entry) public entries;
    mapping(address => uint256) public realizedByAsset;
    mapping(Source => uint256) public realizedBySource;

    event TreasurySet(address indexed treasury);
    event OperatorSet(address indexed operator);
    event Realized(uint256 indexed id, Source source, address indexed asset, uint256 amount, bytes32 venue);
    event Swept(address indexed asset, uint256 amount, address indexed to);

    error Bad();
    error Auth();

    constructor(address treasury_, address owner_) Ownable(owner_) {
        if (treasury_ == address(0) || owner_ == address(0)) revert Bad();
        treasury = treasury_;
        operator = owner_;
    }

    modifier onlyDesk() {
        if (msg.sender != owner && msg.sender != operator) revert Auth();
        _;
    }

    function setTreasury(address t) external onlyOwner {
        if (t == address(0)) revert Bad();
        treasury = t;
        emit TreasurySet(t);
    }

    function setOperator(address o) external onlyOwner {
        if (o == address(0)) revert Bad();
        operator = o;
        emit OperatorSet(o);
    }

    /// @notice Post realized profit. Pulls `amount` of `asset` from the poster into the ledger, then books it.
    function postRealized(Source source, address asset, uint256 amount, bytes32 venue, bytes32 note)
        external
        onlyDesk
        nonReentrant
        returns (uint256 id)
    {
        if (asset == address(0) || amount == 0) revert Bad();
        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);

        id = nextId++;
        entries[id] = Entry({
            source: source,
            asset: asset,
            amount: amount,
            venue: venue,
            note: note,
            at: block.timestamp,
            postedBy: msg.sender
        });
        realizedByAsset[asset] += amount;
        realizedBySource[source] += amount;
        emit Realized(id, source, asset, amount, venue);
    }

    /// @notice Sweep booked inventory to treasury. Revenue compounds reserves — appearances do not.
    function sweep(address asset, uint256 amount) external onlyOwner nonReentrant {
        if (asset == address(0) || amount == 0) revert Bad();
        uint256 bal = IERC20(asset).balanceOf(address(this));
        if (amount > bal) revert Bad();
        IERC20(asset).safeTransfer(treasury, amount);
        emit Swept(asset, amount, treasury);
    }
}
