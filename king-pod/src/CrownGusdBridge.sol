// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

interface IGoldUsd {
    function wrap(uint256 amt, address to) external returns (uint256);
    function unwrap(uint256 amt, address to) external returns (uint256);
    function totalSupply() external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface IAmericaCap {
    function mintCapacity() external view returns (uint256);
}

/// @title CrownGusdBridge
/// @notice Lock eUSD 1:1 into live gUSD. Burn path unwraps eUSD. gUSD counts inside the 100T cap.
contract CrownGusdBridge is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable eusd;
    IGoldUsd public immutable gusd;
    IAmericaCap public immutable capacity;

    event Wrapped(address indexed from, address indexed to, uint256 amt);
    event Unwrapped(address indexed from, address indexed to, uint256 amt);

    error Cap();
    error Zero();

    constructor(address eusd_, address gusd_, address capacity_, address owner_) Ownable(owner_) {
        eusd = IERC20(eusd_);
        gusd = IGoldUsd(gusd_);
        capacity = IAmericaCap(capacity_);
    }

    /// @notice eUSD circulating supply already includes eUSD locked for gUSD.
    function countedInsideCap() public view returns (uint256) {
        return eusd.totalSupply();
    }

    function wrap(uint256 amt, address to) external nonReentrant returns (uint256) {
        if (amt == 0) revert Zero();
        if (to == address(0)) to = msg.sender;
        if (countedInsideCap() > capacity.mintCapacity()) revert Cap();
        eusd.safeTransferFrom(msg.sender, address(this), amt);
        eusd.safeApprove(address(gusd), 0);
        eusd.safeApprove(address(gusd), amt);
        gusd.wrap(amt, to);
        emit Wrapped(msg.sender, to, amt);
        return amt;
    }

    function unwrap(uint256 amt, address to) external nonReentrant returns (uint256) {
        if (amt == 0) revert Zero();
        if (to == address(0)) to = msg.sender;
        IERC20(address(gusd)).safeTransferFrom(msg.sender, address(this), amt);
        gusd.unwrap(amt, to);
        emit Unwrapped(msg.sender, to, amt);
        return amt;
    }
}
