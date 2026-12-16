// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

/// @title KengsCoin
/// @notice People's second currency. Assists the dollar. Backed by eUSD/gUSD inventory held by engines.
contract KengsCoin is Ownable {
    string public constant name = "KengsCoin";
    string public constant symbol = "KENG";
    uint8 public constant decimals = 18;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public minter;

    event Transfer(address indexed from, address indexed to, uint256 amount);
    event Approval(address indexed owner, address indexed spender, uint256 amount);
    event MinterSet(address indexed minter, bool ok);

    error Auth();
    error Zero();
    error Bal();

    constructor(address owner_) Ownable(owner_) {
        minter[owner_] = true;
    }

    function setMinter(address m, bool ok) external onlyOwner {
        minter[m] = ok;
        emit MinterSet(m, ok);
    }

    function mint(address to, uint256 amt) external {
        if (!minter[msg.sender] && msg.sender != owner) revert Auth();
        if (to == address(0) || amt == 0) revert Zero();
        totalSupply += amt;
        balanceOf[to] += amt;
        emit Transfer(address(0), to, amt);
    }

    function burn(uint256 amt) external {
        _burn(msg.sender, amt);
    }

    function burnFrom(address from, uint256 amt) external {
        uint256 a = allowance[from][msg.sender];
        if (a != type(uint256).max) {
            if (a < amt) revert Bal();
            allowance[from][msg.sender] = a - amt;
        }
        _burn(from, amt);
    }

    function approve(address spender, uint256 amt) external returns (bool) {
        allowance[msg.sender][spender] = amt;
        emit Approval(msg.sender, spender, amt);
        return true;
    }

    function transfer(address to, uint256 amt) external returns (bool) {
        _transfer(msg.sender, to, amt);
        return true;
    }

    function transferFrom(address from, address to, uint256 amt) external returns (bool) {
        uint256 a = allowance[from][msg.sender];
        if (a != type(uint256).max) {
            if (a < amt) revert Bal();
            allowance[from][msg.sender] = a - amt;
        }
        _transfer(from, to, amt);
        return true;
    }

    function _transfer(address from, address to, uint256 amt) internal {
        if (to == address(0) || balanceOf[from] < amt) revert Bal();
        balanceOf[from] -= amt;
        balanceOf[to] += amt;
        emit Transfer(from, to, amt);
    }

    function _burn(address from, uint256 amt) internal {
        if (amt == 0 || balanceOf[from] < amt) revert Bal();
        balanceOf[from] -= amt;
        totalSupply -= amt;
        emit Transfer(from, address(0), amt);
    }
}
