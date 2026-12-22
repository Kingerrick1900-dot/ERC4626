// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title LaunchFeeHook
/// @notice Creator-fee splitter for launched coins. Platform 5% to CTR, creator 95%.
/// @dev Working fee component. Not a Uniswap v4 pool hook deployment.
contract LaunchFeeHook is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    address public immutable ctr;
    uint256 public platformBps = 500; // 5%

    mapping(address => address) public creatorOf; // coin -> creator
    mapping(address => uint256) public platformAccrued;
    mapping(address => uint256) public creatorAccrued;

    event CoinRegistered(address indexed coin, address indexed creator);
    event FeeSplit(address indexed coin, address indexed asset, uint256 platform, uint256 creator);

    error Bad();
    error Auth();

    constructor(address ctr_, address owner_) Ownable(owner_) {
        if (ctr_ == address(0)) revert Bad();
        ctr = ctr_;
    }

    function register(address coin, address creator) external onlyOwner {
        if (coin == address(0) || creator == address(0)) revert Bad();
        creatorOf[coin] = creator;
        emit CoinRegistered(coin, creator);
    }

    /// @notice Split a fee that already arrived for `coin`. Caller must have approved this contract.
    function split(address coin, address asset, uint256 amount) external nonReentrant {
        address creator = creatorOf[coin];
        if (creator == address(0) || amount == 0) revert Bad();
        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);
        uint256 platform = (amount * platformBps) / 10_000;
        uint256 toCreator = amount - platform;
        if (platform > 0) IERC20(asset).safeTransfer(ctr, platform);
        if (toCreator > 0) IERC20(asset).safeTransfer(creator, toCreator);
        platformAccrued[asset] += platform;
        creatorAccrued[asset] += toCreator;
        emit FeeSplit(coin, asset, platform, toCreator);
    }
}
