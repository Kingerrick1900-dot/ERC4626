// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";
import {RoutedCreditAdapter} from "../src/RoutedCreditAdapter.sol";

/// @notice Deploy RoutedCreditAdapter. Signing stays on the King's terminal.
contract DeployRoutedCredit is Script {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant EUSD = 0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a;
    address constant GUSD = 0x319A49BB274A826F889C6e7221FA82f24ac8bc5d;
    address constant KING_VAULT = 0xA1aFcb46a64C9173519180458C1cF302179c832a;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        RoutedCreditAdapter adapter = new RoutedCreditAdapter(EUSD, GUSD, KING_VAULT, HOT);
        vm.stopBroadcast();
        console2.log("RoutedCreditAdapter", address(adapter));
        console2.log("seatMatched target", uint256(500_000_000 ether));
        console2.log("selfLoan", uint256(10_000_000 ether));
    }
}
