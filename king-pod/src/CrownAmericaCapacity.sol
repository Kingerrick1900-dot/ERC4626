// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

interface IBorders {
    function bordersSecure() external view returns (bool);
}

interface IERC20Supply {
    function totalSupply() external view returns (uint256);
}

/// @title CrownAmericaCapacity
/// @notice Mint capacity registry. Live deployment: 0x221687c413CBEB9B6EF0F33C63a5e77De859b17e
/// @dev King sets the ceiling with setCapacity. unlockTranche records unlocked headroom. Does not mint.
contract CrownAmericaCapacity is Ownable {
    IERC20Supply public immutable eusd;
    address public attest;
    uint256 public mintCapacity;
    uint256 public trancheSize;
    uint256 public unlockedCapacity;
    bytes32 public lastNavRoot;

    event CapacitySet(uint256 capacity, bytes32 navRoot);
    event TrancheUnlocked(uint256 unlockedCapacity, uint256 trancheSize, bytes32 navRoot);
    event AttestSet(address attest);
    event NavRootSet(bytes32 navRoot);

    error Borders();
    error Cap();
    error Zero();

    constructor(address eusd_, address owner_, uint256 initialCapacity) Ownable(owner_) {
        if (eusd_ == address(0)) revert Zero();
        eusd = IERC20Supply(eusd_);
        mintCapacity = initialCapacity;
        unlockedCapacity = 0;
        emit CapacitySet(initialCapacity, bytes32(0));
    }

    function setAttest(address a) external onlyOwner {
        attest = a;
        emit AttestSet(a);
    }

    /// @notice King dial. Raise or lower the ceiling. Does not mint.
    function setCapacity(uint256 capacity, bytes32 navRoot) external onlyOwner {
        _borders();
        if (capacity < eusd.totalSupply()) revert Cap();
        mintCapacity = capacity;
        lastNavRoot = navRoot;
        emit CapacitySet(capacity, navRoot);
        emit NavRootSet(navRoot);
    }

    function unlockTranche(uint256 amount, bytes32 navRoot) external onlyOwner {
        _borders();
        if (amount == 0) revert Zero();
        uint256 next = unlockedCapacity + amount;
        if (next > mintCapacity) revert Cap();
        unlockedCapacity = next;
        trancheSize = amount;
        lastNavRoot = navRoot;
        emit TrancheUnlocked(unlockedCapacity, amount, navRoot);
        emit NavRootSet(navRoot);
    }

    function minted() public view returns (uint256) {
        return eusd.totalSupply();
    }

    function headroomCapacity() public view returns (uint256) {
        uint256 m = minted();
        return mintCapacity > m ? mintCapacity - m : 0;
    }

    function headroomUnlocked() public view returns (uint256) {
        uint256 m = minted();
        return unlockedCapacity > m ? unlockedCapacity - m : 0;
    }

    function canMint(uint256 amount) external view returns (bool) {
        if (amount == 0) return false;
        if (attest != address(0) && !IBorders(attest).bordersSecure()) return false;
        return amount <= headroomUnlocked();
    }

    function _borders() internal view {
        if (attest != address(0) && !IBorders(attest).bordersSecure()) revert Borders();
    }
}
