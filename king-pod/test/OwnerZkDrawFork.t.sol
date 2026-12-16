// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console2} from "forge-std/Test.sol";
import {IERC20} from "../src/lib/Core.sol";

interface IFlash {
    function fireLive(uint256 amount) external returns (bool, uint256);
}

interface IGate {
    function isProven(address) external view returns (bool);
}

interface ICredit {
    function supply(uint256 amt) external;
    function maxBorrow(address user) external view returns (uint256);
}

interface IAuto {
    function poke() external returns (uint256);
}

/// @notice Owner sequence on Base fork: refresh bound attest, seat credit USDC, draw to Landing.
contract OwnerZkDrawForkTest is Test {
    address constant HOT = 0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1;
    address constant LANDING = 0x5Adcea5319eA9Eac1241B95Ca53690574cFa2357;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant GATE = 0xab2856626BBd8E6fba9dB93783029eB973E8427F;
    address constant CREDIT = 0x20B1513a137b9CB166E2cC15c405e842278E7D1A;
    address constant FLASH = 0x22C07d684ca8D5963A94e17C8e78B9e6105f34F4;
    address constant AUTO = 0x364bEF6c5A3DC2c02D7ECf1e12a2d1F08B0513ba;
    uint256 constant AMT = 700_000e6;
    uint256 constant SEED = 490_000e6;

    function test_owner_refresh_then_draw_when_credit_funded() public {
        vm.createSelectFork(vm.envOr("BASE_RPC_URL", string("https://base-rpc.publicnode.com")));

        assertFalse(IGate(GATE).isProven(HOT));

        vm.startPrank(HOT);
        IERC20(USDC).approve(FLASH, AMT);
        (bool proven,) = IFlash(FLASH).fireLive(AMT);
        vm.stopPrank();
        assertTrue(proven);
        assertTrue(IGate(GATE).isProven(HOT));
        assertEq(ICredit(CREDIT).maxBorrow(HOT), 0);

        // Seat the credit book. Live book is empty; this is the funding step the owner must supply.
        deal(USDC, HOT, SEED);
        vm.startPrank(HOT);
        IERC20(USDC).approve(CREDIT, SEED);
        ICredit(CREDIT).supply(SEED);
        vm.stopPrank();

        uint256 maxB = ICredit(CREDIT).maxBorrow(HOT);
        assertEq(maxB, SEED);

        uint256 before = IERC20(USDC).balanceOf(LANDING);
        uint256 drawn = IAuto(AUTO).poke();
        assertEq(drawn, SEED);
        assertEq(IERC20(USDC).balanceOf(LANDING), before + SEED);
        assertEq(IERC20(USDC).balanceOf(HOT), 0);

        console2.log("OWNER DRAW", drawn);
        console2.log("LANDING", IERC20(USDC).balanceOf(LANDING));
    }
}
