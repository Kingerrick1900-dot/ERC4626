// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";

interface IUniV3Pool {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function slot0()
        external
        view
        returns (uint160 sqrtPriceX96, int24 tick, uint16, uint16, uint16, uint8, bool);
    function liquidity() external view returns (uint128);
}

interface IReserveGate {
    function isProven(address subject) external view returns (bool);
}

/// @title CrownDualOracle
/// @notice Dual input: live UniV3 pool price + ZK/bound reserve proof. No hardcoded $1 peg.
contract CrownDualOracle is Ownable {
    address public immutable usdc;
    IReserveGate public immutable reserves;
    address public reserveSubject;

    mapping(address => address) public poolOf; // collateral -> USDC pool
    mapping(address => uint8) public decimalsOf;

    event PoolSet(address indexed token, address indexed pool, uint8 decimals);
    event SubjectSet(address indexed subject);

    error Bad();
    error NoPool();
    error Empty();

    constructor(address usdc_, address reserves_, address subject_, address owner_) Ownable(owner_) {
        if (usdc_ == address(0) || reserves_ == address(0) || owner_ == address(0)) revert Bad();
        usdc = usdc_;
        reserves = IReserveGate(reserves_);
        reserveSubject = subject_;
    }

    function setPool(address token, address pool, uint8 dec) external onlyOwner {
        if (token == address(0) || pool == address(0) || token == usdc) revert Bad();
        poolOf[token] = pool;
        decimalsOf[token] = dec;
        emit PoolSet(token, pool, dec);
    }

    function setReserveSubject(address subject) external onlyOwner {
        if (subject == address(0)) revert Bad();
        reserveSubject = subject;
        emit SubjectSet(subject);
    }

    /// @notice USDC (6dp) value of `amount` collateral wei. Reverts if no live pool.
    function usdValue(address token, uint256 amount) public view returns (uint256) {
        if (token == usdc) return amount; // USDC is already 6dp cash units
        address pool = poolOf[token];
        if (pool == address(0)) revert NoPool();
        IUniV3Pool p = IUniV3Pool(pool);
        if (p.liquidity() == 0) revert Empty();
        (uint160 sqrtP,,,,,,) = p.slot0();
        if (sqrtP == 0) revert Empty();

        address t0 = p.token0();
        address t1 = p.token1();
        // UniV3 price is already in raw token units. No decimal rewrite. No $1 fallback.
        // (sqrtP / 2^96)^2 without overflowing: amount * sqrtP / 2^96 * sqrtP / 2^96
        if (t0 == token && t1 == usdc) {
            uint256 mid = mulDiv(amount, uint256(sqrtP), 1 << 96);
            return mulDiv(mid, uint256(sqrtP), 1 << 96);
        }
        if (t1 == token && t0 == usdc) {
            uint256 mid = mulDiv(amount, 1 << 96, uint256(sqrtP));
            return mulDiv(mid, 1 << 96, uint256(sqrtP));
        }
        revert Bad();
    }

    function poolPriceReady(address token) external view returns (bool) {
        address pool = poolOf[token];
        if (pool == address(0)) return false;
        try IUniV3Pool(pool).liquidity() returns (uint128 liq) {
            return liq > 0;
        } catch {
            return false;
        }
    }

    function reserveProven() public view returns (bool) {
        return reserves.isProven(reserveSubject);
    }

    /// @notice Dual health: pool readable AND reserve attestation live. No $1 fallback.
    function dualOk(address token) external view returns (bool) {
        return this.poolPriceReady(token) && reserveProven();
    }

    function mulDiv(uint256 a, uint256 b, uint256 d) internal pure returns (uint256) {
        return (a * b) / d;
    }
}
