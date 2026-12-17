// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";
import {YkgvRegistry} from "./YkgvRegistry.sol";

/// @title CrownPassportNative
/// @notice Lending against yKGV reputation plus optional cbBTC/WETH. Liquidation pauses the line. No sovereignty seizure.
contract CrownPassportNative is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    IERC20 public immutable eusd;
    IERC20 public immutable cbbtc;
    IERC20 public immutable weth;
    YkgvRegistry public immutable ykgv;

    uint256 public ltvBps = 5000;
    uint256 public reputationUnit = 1 ether; // credit per reputation point

    struct Line {
        uint256 debt;
        uint256 postedCbbtc;
        uint256 postedWeth;
        bool paused;
    }

    mapping(address => Line) public lines;

    event Borrowed(address indexed who, uint256 amt, uint256 debt);
    event Repaid(address indexed who, uint256 amt, uint256 debt);
    event Posted(address indexed who, address indexed token, uint256 amt);
    event Paused(address indexed who);
    event LtvSet(uint256 ltvBps);

    error Bad();
    error Ltv();
    error PausedLine();
    error Funds();

    constructor(address eusd_, address cbbtc_, address weth_, address ykgv_, address owner_) Ownable(owner_) {
        eusd = IERC20(eusd_);
        cbbtc = IERC20(cbbtc_);
        weth = IERC20(weth_);
        ykgv = YkgvRegistry(ykgv_);
    }

    function setLtv(uint256 bps) external onlyOwner {
        if (bps == 0 || bps > 8000) revert Bad();
        ltvBps = bps;
        emit LtvSet(bps);
    }

    function creditLimit(address who) public view returns (uint256) {
        uint256 rep = ykgv.score(who) * reputationUnit;
        // Hard collateral counted at unit notionals for the native passport book.
        uint256 hard = lines[who].postedCbbtc * 1e10 + lines[who].postedWeth; // cbBTC 8dp -> 18dp
        return ((rep + hard) * ltvBps) / 10_000;
    }

    function post(bool useCbBtc, uint256 amt) external nonReentrant {
        if (amt == 0) revert Bad();
        if (useCbBtc) {
            cbbtc.safeTransferFrom(msg.sender, address(this), amt);
            lines[msg.sender].postedCbbtc += amt;
            emit Posted(msg.sender, address(cbbtc), amt);
        } else {
            weth.safeTransferFrom(msg.sender, address(this), amt);
            lines[msg.sender].postedWeth += amt;
            emit Posted(msg.sender, address(weth), amt);
        }
    }

    function borrow(uint256 amt) external nonReentrant {
        Line storage L = lines[msg.sender];
        if (L.paused) revert PausedLine();
        if (amt == 0) revert Bad();
        if (L.debt + amt > creditLimit(msg.sender)) revert Ltv();
        if (eusd.balanceOf(address(this)) < amt) revert Funds();
        L.debt += amt;
        eusd.safeTransfer(msg.sender, amt);
        emit Borrowed(msg.sender, amt, L.debt);
    }

    function repay(uint256 amt) external nonReentrant {
        Line storage L = lines[msg.sender];
        if (amt == 0 || L.debt == 0) revert Bad();
        if (amt > L.debt) amt = L.debt;
        eusd.safeTransferFrom(msg.sender, address(this), amt);
        L.debt -= amt;
        if (L.debt <= creditLimit(msg.sender)) L.paused = false;
        emit Repaid(msg.sender, amt, L.debt);
    }

    /// @notice Health breach pauses the line. Collateral stays put.
    function pauseIfUnhealthy(address who) external {
        if (lines[who].debt > creditLimit(who)) {
            lines[who].paused = true;
            emit Paused(who);
        }
    }
}
