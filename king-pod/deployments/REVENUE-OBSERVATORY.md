# Revenue Observatory

**Snapshot time:** 2026-12-18 · America/Los_Angeles  
**Contract:** `0x9259C6085fD234BBF455075d5CFAFfe520F462Ca`  
**Rule:** Capacity is **Capacity**. Unverified amounts display as **$0**. No reserves claim.

## Live observatory (`snapshot`)

| Field | Value | Label |
|--|--|--|
| Capacity | `200_000_000e6` | **Capacity** ($200M ceiling) |
| Verified hook fees | `22` USDC units ($0.000022) | realized KingVault receipt |
| Solver routing fees | `11` USDC units ($0.000011) | realized KingVault receipt |
| Treasury USDC (KingVault) | `36` units ($0.000036) | includes prior dust `3` |
| Operating expenses | `0` | unverified → **$0** |
| Net retained | `33` units ($0.000033) | verified fees only |
| Redemption depth | `22_488` USDC units ($0.022488) | segregated pool, law holds |
| Engine liquidity | `0` | **not cash / not reserves** |

## What is not revenue

- $200M capacity
- eUSD / gUSD inventory on HOT or RoutedCreditAdapter
- Flash attest thresholds
- Unseated V2 liquidity (`0`)

## Rails

| Piece | Address |
|--|--|
| SovereignCreditEngine V1 | `0xC39a8B1153220f9D60b5a496D705076C2303B123` |
| SovereignCreditEngineV2 | `0xC3498C9bc98F1BB8897C45b4150FE1d25B82421E` |
| CrownDualOracle | `0x55a51ccDBFf1B12fCBaF83A9e604CA1f00640855` |
| SegregatedUsdcPool | `0xc01F53E9953680e5bF73CDBE3014CbA90aB906B9` |
| CrownFeeHarvester | `0xED051466A88985EE31f38452557aa46e8C0B9057` |
| CrownTermsBook | `0x1A45e227a6322aA552Abc9cb7d6a24BEB9d8BfB5` |
| CodeBorrowGateway | `0x4684731eb6d23c5d8dc57084382975DabF1f3484` |
| DeskPnLLedger | `0xe6f81e46434f46C9DF875C40cd893924f995d3D6` |
| KingVault | `0xA1aFcb46a64C9173519180458C1cF302179c832a` |
