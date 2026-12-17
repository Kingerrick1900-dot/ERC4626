// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console2} from "forge-std/Test.sol";
import {IERC20} from "../src/lib/Core.sol";

interface IFlash {
    function fireLive(uint256 amount) external returns (bool proven, uint256 landingDelta);
}

interface IGate {
    function isProven(address) external view returns (bool);
    function attestations(address) external view returns (uint256 threshold, uint256 provenAt, bool valid);
}

interface ICredit {
    function maxBorrow(address user) external view returns (uint256);
}

/// @notice Authorized sequence on Base fork: seat HOT dust on Landing, then fireLive at Morpho depth.
contract SeedAndMaxProofFork is Test {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant LANDING = 0x5Adcea5319eA9Eac1241B95Ca53690574cFa2357;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    address constant MORPHO = 0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb;
    address constant GATE = 0xab2856626BBd8E6fba9dB93783029eB973E8427F;
    address constant CREDIT = 0x20B1513a137b9CB166E2cC15c405e842278E7D1A;
    address constant FLASH = 0x22C07d684ca8D5963A94e17C8e78B9e6105f34F4;

    function test_seed_dust_then_fire_morpho_depth_proof() public {
        vm.createSelectFork(vm.envOr("BASE_RPC_URL", string("https://base-rpc.publicnode.com")));

        uint256 usdcDust = IERC20(USDC).balanceOf(HOT);
        uint256 wethDust = IERC20(WETH).balanceOf(HOT);
        uint256 cbDust = IERC20(CBBTC).balanceOf(HOT);
        uint256 morphoUsdc = IERC20(USDC).balanceOf(MORPHO);
        uint256 landingBefore = IERC20(USDC).balanceOf(LANDING);

        console2.log("usdcDust", usdcDust);
        console2.log("wethDust", wethDust);
        console2.log("cbDust", cbDust);
        console2.log("morphoUsdc", morphoUsdc);

        vm.startPrank(HOT);
        if (usdcDust > 0) IERC20(USDC).transfer(LANDING, usdcDust);
        if (wethDust > 0) IERC20(WETH).transfer(LANDING, wethDust);
        if (cbDust > 0) IERC20(CBBTC).transfer(LANDING, cbDust);

        // Use live Morpho balance, capped under the authorized 204e6 USDC ceiling when depth allows.
        uint256 amount = 204_000_000e6;
        if (morphoUsdc < amount) amount = morphoUsdc;
        require(amount >= 700_000e6, "DEPTH");

        IERC20(USDC).approve(FLASH, amount);
        (bool proven, uint256 landingDelta) = IFlash(FLASH).fireLive(amount);
        vm.stopPrank();

        assertTrue(proven);
        assertTrue(IGate(GATE).isProven(HOT));
        (uint256 thr,, bool valid) = IGate(GATE).attestations(HOT);
        assertEq(thr, amount);
        assertTrue(valid);
        assertEq(IERC20(USDC).balanceOf(HOT), 0);
        assertEq(IERC20(USDC).balanceOf(LANDING), landingBefore + usdcDust);
        assertEq(ICredit(CREDIT).maxBorrow(HOT), 0);

        console2.log("provenAmount", amount);
        console2.log("landingDelta", landingDelta);
        console2.log("landingUsdc", IERC20(USDC).balanceOf(LANDING));
        console2.log("maxBorrow", ICredit(CREDIT).maxBorrow(HOT));
        console2.log("creditUsdc", IERC20(USDC).balanceOf(CREDIT));
    }
}
