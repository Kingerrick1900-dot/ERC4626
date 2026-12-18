// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console2} from "forge-std/Script.sol";
import {CrownDualOracle} from "../src/CrownDualOracle.sol";
import {SegregatedUsdcPool} from "../src/SegregatedUsdcPool.sol";
import {SovereignCreditEngineV2} from "../src/SovereignCreditEngineV2.sol";
import {CrownTermsBook} from "../src/CrownTermsBook.sol";
import {CodeBorrowGateway} from "../src/CodeBorrowGateway.sol";
import {CrownFeeHarvester} from "../src/CrownFeeHarvester.sol";
import {RevenueObservatory} from "../src/RevenueObservatory.sol";

contract DeployMachineSeat is Script {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    address constant VAULT = 0xA1aFcb46a64C9173519180458C1cF302179c832a;
    address constant GATE = 0xab2856626BBd8E6fba9dB93783029eB973E8427F;
    address constant YKGV = 0xDF927C60ECad6ff26D01d898c5B9447a7324C054;
    address constant PASSPORT = 0x1bf2F5F7361A99B0Ccf6D01E6e4c2af5c2aCF59F;
    address constant SOLVER = 0x7c48a7fAA294C4b04002f65FA03F7C5ce952B637;
    address constant DESK = 0xe6f81e46434f46C9DF875C40cd893924f995d3D6;
    address constant WETH_POOL = 0xd0b53D9277642d899DF5C87A3966A349A798F224;
    address constant CBBTC_POOL = 0xfBB6Eed8e7aa03B138556eeDaF5D271A5E1e43ef;
    address constant ROUTER = 0x2626664c2603336E57B271c5C0b26F421741e481;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        CrownDualOracle oracle = new CrownDualOracle(USDC, GATE, HOT, HOT);
        oracle.setPool(WETH, WETH_POOL, 18);
        oracle.setPool(CBBTC, CBBTC_POOL, 8);

        SegregatedUsdcPool pool = new SegregatedUsdcPool(USDC, 1_000_000e6, HOT);
        SovereignCreditEngineV2 v2 = new SovereignCreditEngineV2(USDC, address(oracle), YKGV, VAULT, HOT);
        v2.setCollateral(WETH, 6_000, 0, false);
        v2.setCollateral(CBBTC, 6_000, 0, false);

        CrownTermsBook terms = new CrownTermsBook(HOT);
        terms.setRails(address(v2), PASSPORT, SOLVER, address(oracle), address(pool));

        CodeBorrowGateway gateway =
            new CodeBorrowGateway(address(v2), address(terms), PASSPORT, SOLVER, HOT);
        CrownFeeHarvester harvester = new CrownFeeHarvester(VAULT, ROUTER, HOT);
        RevenueObservatory observatory =
            new RevenueObservatory(address(v2), address(harvester), DESK, address(pool), USDC, VAULT);

        vm.stopBroadcast();

        console2.log("CrownDualOracle", address(oracle));
        console2.log("SegregatedUsdcPool", address(pool));
        console2.log("SovereignCreditEngineV2", address(v2));
        console2.log("CrownTermsBook", address(terms));
        console2.log("CodeBorrowGateway", address(gateway));
        console2.log("CrownFeeHarvester", address(harvester));
        console2.log("RevenueObservatory", address(observatory));
        console2.log("capacity", v2.CAPACITY());
    }
}
