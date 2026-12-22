// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title CrownSignedToll
/// @notice Fee-in-quote toll. Payer signs the quote. Crown cut settles to CTR in the same call.
/// @dev Internal Crown wallets cannot pay themselves and call it revenue.
contract CrownSignedToll is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    address public immutable ctr;
    uint256 public swapFeeBps = 30; // 0.30%
    uint256 public bridgeFeeBps = 40;
    uint256 public earnFeeBps = 10;
    uint256 public borrowFeeBps = 25;

    mapping(address => bool) public internalWallet;
    mapping(bytes32 => bool) public usedQuote;

    event TollCaptured(
        bytes32 indexed quoteId,
        address indexed payer,
        address indexed asset,
        uint256 gross,
        uint256 fee,
        uint256 net,
        uint8 lane
    );
    event FeesSet(uint256 swapFeeBps, uint256 bridgeFeeBps, uint256 earnFeeBps, uint256 borrowFeeBps);

    error Bad();
    error Expired();
    error Replay();
    error Internal();
    error Sig();
    error Fee();

    struct Quote {
        address payer;
        address asset;
        uint256 gross;
        uint256 fee;
        uint256 deadline;
        uint8 lane; // 1 swap, 2 bridge, 3 earn, 4 borrow
        bytes32 quoteId;
    }

    constructor(address ctr_, address owner_) Ownable(owner_) {
        if (ctr_ == address(0) || owner_ == address(0)) revert Bad();
        ctr = ctr_;
        internalWallet[owner_] = true;
        internalWallet[ctr_] = true;
    }

    function setInternal(address who, bool on) external onlyOwner {
        internalWallet[who] = on;
    }

    function setFees(uint256 swapBps, uint256 bridgeBps, uint256 earnBps, uint256 borrowBps) external onlyOwner {
        if (swapBps < 30 || swapBps > 50 || bridgeBps < 30 || bridgeBps > 50) revert Fee();
        if (earnBps != 10 || borrowBps != 25) revert Fee();
        swapFeeBps = swapBps;
        bridgeFeeBps = bridgeBps;
        earnFeeBps = earnBps;
        borrowFeeBps = borrowBps;
        emit FeesSet(swapBps, bridgeBps, earnBps, borrowBps);
    }

    function feeFor(uint8 lane, uint256 gross) public view returns (uint256) {
        uint256 bps = lane == 1 ? swapFeeBps : lane == 2 ? bridgeFeeBps : lane == 3 ? earnFeeBps : lane == 4 ? borrowFeeBps : 0;
        if (bps == 0) revert Bad();
        return (gross * bps) / 10_000;
    }

    function quoteDigest(Quote calldata q) public view returns (bytes32) {
        return keccak256(
            abi.encodePacked(
                "\x19Ethereum Signed Message:\n32",
                keccak256(abi.encode(block.chainid, address(this), q.payer, q.asset, q.gross, q.fee, q.deadline, q.lane, q.quoteId))
            )
        );
    }

    /// @notice Simulation view for agents: gross, fee, net, repayment obligation unchanged for borrow principal display.
    function preview(uint8 lane, uint256 gross)
        external
        view
        returns (uint256 fee, uint256 net, address recipient)
    {
        fee = feeFor(lane, gross);
        net = gross - fee;
        recipient = ctr;
    }

    function settle(Quote calldata q, bytes calldata sig) external nonReentrant {
        if (block.timestamp > q.deadline) revert Expired();
        if (usedQuote[q.quoteId]) revert Replay();
        if (internalWallet[q.payer]) revert Internal();
        if (q.payer == address(0) || q.gross == 0 || q.fee != feeFor(q.lane, q.gross)) revert Bad();
        if (_recover(quoteDigest(q), sig) != q.payer) revert Sig();

        usedQuote[q.quoteId] = true;
        IERC20(q.asset).safeTransferFrom(q.payer, ctr, q.fee);
        emit TollCaptured(q.quoteId, q.payer, q.asset, q.gross, q.fee, q.gross - q.fee, q.lane);
    }

    function _recover(bytes32 digest, bytes calldata sig) internal pure returns (address) {
        if (sig.length != 65) return address(0);
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := calldataload(sig.offset)
            s := calldataload(add(sig.offset, 32))
            v := byte(0, calldataload(add(sig.offset, 64)))
        }
        if (v < 27) v += 27;
        return ecrecover(digest, v, r, s);
    }
}
