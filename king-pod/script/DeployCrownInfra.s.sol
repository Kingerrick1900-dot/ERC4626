// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";
import {SovereignCreditEngine} from "../src/SovereignCreditEngine.sol";
import {DeskPnLLedger} from "../src/DeskPnLLedger.sol";

/// @notice Deploy Identity A credit engine + Identity B PnL ledger.
/// @dev Env: PRIVATE_KEY. Owner = HOT. Self-loan stays frozen on the engine.
contract DeployCrownInfra is Script {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant EUSD = 0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a;
    address constant KING_VAULT = 0xA1aFcb46a64C9173519180458C1cF302179c832a;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        SovereignCreditEngine credit = new SovereignCreditEngine(EUSD, KING_VAULT, HOT);
        DeskPnLLedger desk = new DeskPnLLedger(KING_VAULT, HOT);

        credit.setLimits(10_000_000 ether, 7_000, 50, 100);

        vm.stopBroadcast();

        console2.log("SovereignCreditEngine", address(credit));
        console2.log("DeskPnLLedger", address(desk));
        console2.log("selfLoanFrozen", credit.selfLoanFrozen());
        console2.log("feeSink", KING_VAULT);
    }
}
