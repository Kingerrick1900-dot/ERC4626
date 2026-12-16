// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

/// @title KengsOilRail
/// @notice Oil priced in gUSD. Settlement pays the treasury in gUSD.
contract KengsOilRail is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable gusd;
    address public treasury;
    uint256 public gusdPerBarrel;

    event PriceSet(uint256 gusdPerBarrel);
    event Settled(address indexed buyer, uint256 barrels, uint256 paid);

    error Bad();
    error Price();

    constructor(address gusd_, address treasury_, address owner_) Ownable(owner_) {
        gusd = IERC20(gusd_);
        treasury = treasury_;
    }

    function setPrice(uint256 price) external onlyOwner {
        if (price == 0) revert Price();
        gusdPerBarrel = price;
        emit PriceSet(price);
    }

    function setTreasury(address t) external onlyOwner {
        if (t == address(0)) revert Bad();
        treasury = t;
    }

    function quote(uint256 barrels) public view returns (uint256) {
        return barrels * gusdPerBarrel;
    }

    function settle(uint256 barrels) external nonReentrant returns (uint256 paid) {
        if (barrels == 0 || gusdPerBarrel == 0) revert Bad();
        paid = quote(barrels);
        gusd.safeTransferFrom(msg.sender, treasury, paid);
        emit Settled(msg.sender, barrels, paid);
    }
}
