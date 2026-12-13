// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";
import {KengsCoin} from "../src/KengsCoin.sol";
import {CrownGusdBridge} from "../src/CrownGusdBridge.sol";
import {YkgvRegistry} from "../src/YkgvRegistry.sol";
import {KengsAdjustable} from "../src/KengsAdjustable.sol";
import {KengsGrantEngine} from "../src/KengsGrantEngine.sol";
import {KengsLoanEngine} from "../src/KengsLoanEngine.sol";
import {CrownPassportNative} from "../src/CrownPassportNative.sol";
import {KengsFiatRail} from "../src/KengsFiatRail.sol";
import {KengsOilRail} from "../src/KengsOilRail.sol";

/// @notice Deploy the KengsCoin nation rails. Env: PRIVATE_KEY. Owner = HOT.
contract DeployKengsNation is Script {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant EUSD = 0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a;
    address constant GUSD = 0x319A49BB274A826F889C6e7221FA82f24ac8bc5d;
    address constant CAP = 0x221687c413CBEB9B6EF0F33C63a5e77De859b17e;
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant KING_VAULT = 0xA1aFcb46a64C9173519180458C1cF302179c832a;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        KengsCoin keng = new KengsCoin(HOT);
        CrownGusdBridge bridge = new CrownGusdBridge(EUSD, GUSD, CAP, HOT);
        YkgvRegistry ykgv = new YkgvRegistry(HOT);
        KengsAdjustable adj = new KengsAdjustable(HOT);
        KengsGrantEngine grants = new KengsGrantEngine(address(keng), HOT);
        grants.setAdjust(address(adj));
        keng.setMinter(address(grants), true);

        KengsLoanEngine loans =
            new KengsLoanEngine(EUSD, GUSD, address(ykgv), KING_VAULT, address(grants), HOT, HOT);
        loans.setAdjust(address(adj));

        CrownPassportNative passport = new CrownPassportNative(EUSD, CBBTC, WETH, address(ykgv), HOT);
        KengsFiatRail fiat = new KengsFiatRail(address(keng), EUSD, HOT);
        KengsOilRail oil = new KengsOilRail(GUSD, KING_VAULT, HOT);

        vm.stopBroadcast();

        console2.log("KengsCoin", address(keng));
        console2.log("CrownGusdBridge", address(bridge));
        console2.log("YkgvRegistry", address(ykgv));
        console2.log("KengsAdjustable", address(adj));
        console2.log("KengsGrantEngine", address(grants));
        console2.log("KengsLoanEngine", address(loans));
        console2.log("CrownPassportNative", address(passport));
        console2.log("KengsFiatRail", address(fiat));
        console2.log("KengsOilRail", address(oil));
        console2.log("capacityLive", CAP);
    }
}
