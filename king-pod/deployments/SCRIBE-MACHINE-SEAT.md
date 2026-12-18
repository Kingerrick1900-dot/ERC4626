# Scribe handoff — $200M capacity + machine terms

**Doctrine:** Capacity ≠ cash. Capacity ≠ reserves. Capacity ≠ revenue.  
**Self-loan:** frozen. **Borrower:** human or code.  
**Executed:** 2026-12-18 · Base

## Success board

| # | Condition | Status |
|--|--|--|
| 1 | $200M capacity seated and labeled Capacity | **DONE** — V1 `maxLine=200_000_000e18`; V2 `CAPACITY=200_000_000e6` |
| 2 | Micro fee-rail receipt on-chain | **DONE** — harvest `0x28ba485e…a71b` |
| 3 | Segregated USDC pool + dual oracle | **DONE** — depth `$0.022488`; gUSD price reverts `NoPool` |
| 4 | Machine-readable terms published | **DONE** — `borrower-terms.json` + on-chain hash |
| 5 | First code-driven borrower draw + net-revenue receipt | **NOT EXECUTED** — V2 liquidity is `0`; no independent borrower posted collateral. Path is armed. No fake draw. |

## Live addresses

| Piece | Address |
|--|--|
| V1 engine (named) | `0xC39a8B1153220f9D60b5a496D705076C2303B123` |
| V2 code-borrow engine | `0xC3498C9bc98F1BB8897C45b4150FE1d25B82421E` |
| Dual oracle | `0x55a51ccDBFf1B12fCBaF83A9e604CA1f00640855` |
| Segregated USDC pool | `0xc01F53E9953680e5bF73CDBE3014CbA90aB906B9` |
| Fee harvester | `0xED051466A88985EE31f38452557aa46e8C0B9057` |
| Terms book | `0x1A45e227a6322aA552Abc9cb7d6a24BEB9d8BfB5` |
| Code gateway | `0x4684731eb6d23c5d8dc57084382975DabF1f3484` |
| Observatory | `0x9259C6085fD234BBF455075d5CFAFfe520F462Ca` |
| Passport | `0x1bf2F5F7361A99B0Ccf6D01E6e4c2af5c2aCF59F` |
| ZK / bound reserves | `0xab2856626BBd8E6fba9dB93783029eB973E8427F` |
| ERC-7683 settle gate | `0x7c48a7fAA294C4b04002f65FA03F7C5ce952B637` |

## Step receipts

### 1 — Capacity
- V1 `setLimits(200_000_000e18, …)` `0x120fa42f1bf4afe373a01560a1f135d64a7751ffe77a4753a2746de610aa2d22`
- V1 `selfLoanFrozen=true` · V1 liquidity `0`
- V2 live, self-loan frozen, WETH/cbBTC LTV 60%, gUSD closed

### 2 — Fee rail
- Wrap `0.000015` ETH → WETH `0x9f63bb5b…1443`
- Harvest swap→fee→KingVault `0x28ba485e32304b28ead902236580586a153920a917d8da66f9d9c80df779a71b`
- Events: CrownHookFee `22` · SolverRouteFee `11` · HarvestReceipt · KingVaultReceipt `33`
- KingVault USDC `3` → `36`

### 3 — Oracle + pool
- WETH pool price live: 1 WETH ≈ `$1,502.13`
- cbBTC pool price live: 1 cbBTC ≈ `$45,675.46`
- Reserve proof: `true`
- gUSD: `NoPool` (no $1 peg)
- Pool deposit `0xbe65e5cb…cf12` · depth `22488` · `lawHolds=true`

### 4 — Terms
- Published hash `0x5e202133ccdd2e588540d04b7be3d58f61c741495ce776dbb3dc6b8a49b82c79`
- Tx `0xd5bebb13…c97c`
- File: `borrower-terms.json`

### 5 — Code path
- Pause on `0xb65aab87…2680` · pause off `0x30be161e…a306` · armed `0xb01190cb…0aad`
- Gateway `quote()` returns capacity `$200M`, cash `0`
- First draw blocked on seated USDC + independent agent collateral

## Non-negotiables held

- No self-loan
- No circular volume
- Capacity not reported as reserves or revenue
- First draw not fabricated
