// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20, SafeTransfer, Ownable, ReentrancyGuard} from "./lib/Core.sol";

interface ISwapRouter02 {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }

    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/// @title CrownFeeHarvester
/// @notice Micro fee-rail: swap → route → fee → harvest → KingVault. Not a borrow cycle.
contract CrownFeeHarvester is Ownable, ReentrancyGuard {
    using SafeTransfer for IERC20;

    address public immutable kingVault;
    ISwapRouter02 public immutable router;
    uint256 public hookFeeBps = 10; // 0.10% Crown hook
    uint256 public solverFeeBps = 5; // 0.05% solver route
    uint256 public harvestedUsdc;
    uint256 public harvestedHook;
    uint256 public harvestedSolver;

    event CrownHookFee(address indexed asset, uint256 amount, address indexed vault);
    event SolverRouteFee(address indexed asset, uint256 amount, address indexed vault);
    event HarvestReceipt(address indexed asset, uint256 hookFee, uint256 solverFee, uint256 toVault);
    event KingVaultReceipt(address indexed vault, address indexed asset, uint256 amount);
    event FeesSet(uint256 hookFeeBps, uint256 solverFeeBps);

    error Bad();
    error Funds();

    constructor(address vault_, address router_, address owner_) Ownable(owner_) {
        if (vault_ == address(0) || router_ == address(0) || owner_ == address(0)) revert Bad();
        kingVault = vault_;
        router = ISwapRouter02(router_);
    }

    function setFees(uint256 hookBps, uint256 solverBps) external onlyOwner {
        if (hookBps > 100 || solverBps > 100) revert Bad(); // micro proof caps
        hookFeeBps = hookBps;
        solverFeeBps = solverBps;
        emit FeesSet(hookBps, solverBps);
    }

    /// @notice Swap tokenIn→tokenOut, take hook+solver fees to KingVault, return remainder to owner.
    function swapRouteHarvest(
        address tokenIn,
        address tokenOut,
        uint24 poolFee,
        uint256 amountIn,
        uint256 minOut
    ) external onlyOwner nonReentrant returns (uint256 toOwner) {
        if (amountIn == 0 || tokenIn == address(0) || tokenOut == address(0)) revert Bad();
        IERC20(tokenIn).safeTransferFrom(msg.sender, address(this), amountIn);
        IERC20(tokenIn).safeApprove(address(router), amountIn);

        uint256 outAmt = router.exactInputSingle(
            ISwapRouter02.ExactInputSingleParams({
                tokenIn: tokenIn,
                tokenOut: tokenOut,
                fee: poolFee,
                recipient: address(this),
                amountIn: amountIn,
                amountOutMinimum: minOut,
                sqrtPriceLimitX96: 0
            })
        );
        if (outAmt == 0) revert Funds();

        uint256 hookFee = (outAmt * hookFeeBps) / 10_000;
        uint256 solverFee = (outAmt * solverFeeBps) / 10_000;
        uint256 fees = hookFee + solverFee;
        toOwner = outAmt - fees;

        IERC20 out = IERC20(tokenOut);
        if (hookFee > 0) {
            out.safeTransfer(kingVault, hookFee);
            harvestedHook += hookFee;
            emit CrownHookFee(tokenOut, hookFee, kingVault);
        }
        if (solverFee > 0) {
            out.safeTransfer(kingVault, solverFee);
            harvestedSolver += solverFee;
            emit SolverRouteFee(tokenOut, solverFee, kingVault);
        }
        if (fees > 0) {
            harvestedUsdc += fees;
            emit HarvestReceipt(tokenOut, hookFee, solverFee, fees);
            emit KingVaultReceipt(kingVault, tokenOut, fees);
        }
        if (toOwner > 0) out.safeTransfer(msg.sender, toOwner);
    }
}
