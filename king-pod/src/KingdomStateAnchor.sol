// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title KingdomStateAnchor
/// @notice Public receipt poster. Anyone may anchor a portable-kingdom state root.
/// @dev Verification is the posted root itself. Private treasury stays off-chain.
contract KingdomStateAnchor {
    struct Anchor {
        bytes32 receiptRoot;
        uint256 height;
        uint256 postedAt;
        address poster;
    }

    mapping(bytes32 => Anchor) public anchors;
    bytes32 public latestRoot;

    event Anchored(bytes32 indexed stateRoot, bytes32 indexed receiptRoot, uint256 height, address poster);

    error Bad();

    function anchor(bytes32 stateRoot, bytes32 receiptRoot, uint256 height) external {
        if (stateRoot == bytes32(0) || receiptRoot == bytes32(0)) revert Bad();
        anchors[stateRoot] = Anchor(receiptRoot, height, block.timestamp, msg.sender);
        latestRoot = stateRoot;
        emit Anchored(stateRoot, receiptRoot, height, msg.sender);
    }

    function verify(bytes32 stateRoot, bytes32 receiptRoot, uint256 height) external view returns (bool) {
        Anchor memory a = anchors[stateRoot];
        return a.receiptRoot == receiptRoot && a.height == height && a.postedAt != 0;
    }
}
