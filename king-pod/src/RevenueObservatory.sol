// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "./lib/Core.sol";
import {SovereignCreditEngineV2} from "./SovereignCreditEngineV2.sol";
import {CrownFeeHarvester} from "./CrownFeeHarvester.sol";
import {DeskPnLLedger} from "./DeskPnLLedger.sol";
import {SegregatedUsdcPool} from "./SegregatedUsdcPool.sol";

/// @title RevenueObservatory
/// @notice Capacity is labeled capacity. Unverified revenue reads as zero.
contract RevenueObservatory {
    SovereignCreditEngineV2 public immutable engine;
    CrownFeeHarvester public immutable harvester;
    DeskPnLLedger public immutable desk;
    SegregatedUsdcPool public immutable pool;
    IERC20 public immutable usdc;
    address public immutable kingVault;

    constructor(address engine_, address harvester_, address desk_, address pool_, address usdc_, address vault_) {
        engine = SovereignCreditEngineV2(engine_);
        harvester = CrownFeeHarvester(harvester_);
        desk = DeskPnLLedger(desk_);
        pool = SegregatedUsdcPool(pool_);
        usdc = IERC20(usdc_);
        kingVault = vault_;
    }

    function snapshot()
        external
        view
        returns (
            uint256 capacityUsd6,
            uint256 verifiedFeesUsd6,
            uint256 solverFeesUsd6,
            uint256 treasuryUsdc,
            uint256 operatingExpensesUsd6,
            uint256 netRetainedUsd6,
            uint256 redemptionDepthUsd6,
            uint256 engineLiquidityUsd6
        )
    {
        capacityUsd6 = engine.CAPACITY();
        verifiedFeesUsd6 = harvester.harvestedHook() + engine.accruedFees();
        solverFeesUsd6 = harvester.harvestedSolver();
        treasuryUsdc = usdc.balanceOf(kingVault);
        operatingExpensesUsd6 = 0; // unverified opex displays as 0
        uint256 verified = verifiedFeesUsd6 + solverFeesUsd6;
        netRetainedUsd6 = verified; // expenses unverified → not subtracted as if known
        redemptionDepthUsd6 = pool.depth();
        engineLiquidityUsd6 = engine.liquidity();
    }
}
