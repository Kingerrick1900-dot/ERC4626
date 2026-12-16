// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";
import {KengsCoin} from "./KengsCoin.sol";

/// @title KengsFiatRail
/// @notice Bank redemption: KengsCoin to eUSD. Bank marks KYC. Need stays a ZK commitment off the name.
contract KengsFiatRail is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    KengsCoin public immutable keng;
    IERC20 public immutable eusd;
    mapping(address => bool) public bank;
    mapping(address => bool) public kycOk;

    event BankSet(address indexed bank, bool ok);
    event KycSet(address indexed who, bool ok);
    event Redeemed(address indexed who, address indexed bank, uint256 amt);

    error Auth();
    error Kyc();
    error Bad();
    error Funds();

    constructor(address keng_, address eusd_, address owner_) Ownable(owner_) {
        keng = KengsCoin(keng_);
        eusd = IERC20(eusd_);
    }

    function setBank(address b, bool ok) external onlyOwner {
        bank[b] = ok;
        emit BankSet(b, ok);
    }

    function setKyc(address who, bool ok) external {
        if (!bank[msg.sender] && msg.sender != owner) revert Auth();
        kycOk[who] = ok;
        emit KycSet(who, ok);
    }

    function redeem(uint256 amt, address bank_) external nonReentrant {
        if (amt == 0) revert Bad();
        if (!bank[bank_]) revert Auth();
        if (!kycOk[msg.sender]) revert Kyc();
        if (eusd.balanceOf(address(this)) < amt) revert Funds();
        keng.transferFrom(msg.sender, address(this), amt);
        keng.burn(amt);
        eusd.safeTransfer(msg.sender, amt);
        emit Redeemed(msg.sender, bank_, amt);
    }
}
