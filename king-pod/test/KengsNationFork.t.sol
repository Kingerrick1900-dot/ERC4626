// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console2} from "forge-std/Test.sol";
import {KengsCoin} from "../src/KengsCoin.sol";
import {CrownGusdBridge} from "../src/CrownGusdBridge.sol";
import {YkgvRegistry} from "../src/YkgvRegistry.sol";
import {KengsAdjustable} from "../src/KengsAdjustable.sol";
import {KengsGrantEngine} from "../src/KengsGrantEngine.sol";
import {KengsLoanEngine} from "../src/KengsLoanEngine.sol";
import {CrownPassportNative} from "../src/CrownPassportNative.sol";
import {KengsFiatRail} from "../src/KengsFiatRail.sol";
import {KengsOilRail} from "../src/KengsOilRail.sol";

/// @notice Base fork: deploy the nation rails as HOT and prove the gUSD bridge reads live cap.
contract KengsNationForkTest is Test {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant EUSD = 0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a;
    address constant GUSD = 0x319A49BB274A826F889C6e7221FA82f24ac8bc5d;
    address constant CAP = 0x221687c413CBEB9B6EF0F33C63a5e77De859b17e;
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant KING_VAULT = 0xA1aFcb46a64C9173519180458C1cF302179c832a;

    function test_fork_deploy_nation_rails() public {
        string memory rpc = vm.envOr("BASE_RPC_URL", string("https://base-rpc.publicnode.com"));
        vm.createSelectFork(rpc);

        vm.startPrank(HOT);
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
        vm.stopPrank();

        assertEq(keng.owner(), HOT);
        assertEq(bridge.countedInsideCap() > 0, true);
        assertEq(address(passport) != address(0), true);
        assertEq(address(fiat) != address(0), true);
        assertEq(address(oil) != address(0), true);
        assertEq(address(loans) != address(0), true);
        console2.log("FORK DEPLOY OK");
        console2.log("countedInsideCap", bridge.countedInsideCap());
        console2.log("keng", address(keng));
        console2.log("bridge", address(bridge));
        console2.log("grants", address(grants));
        console2.log("loans", address(loans));
    }
}
