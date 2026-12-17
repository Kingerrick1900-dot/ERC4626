# KESOV live inventory (Base)

**Verified:** 2026-12-16 · America/Los_Angeles  
**RPC:** `https://mainnet.base.org`  
**Rule:** Inventory ≠ cash. Attest ≠ spendable USDC. Seated eUSD is accounting until redeemed or lent to an external counterparty.

## Wallets

| Role | Address | Notes |
|--|--|--|
| HOT / King | `0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1` | Signer; gas tight (~0.00013 ETH) |
| Landing | `0x5Adcea5319eA9Eac1241B95Ca53690574cFa2357` | Exit sink |
| KingVault | `0xA1aFcb46a64C9173519180458C1cF302179c832a` | Fee trough (EOA) |

## Snapshot (HOT + adapter)

| Asset / field | Amount |
|--|--|
| HOT eUSD | `2_500_000_000e18` (after 500M seat) |
| HOT gUSD | `~1_591_999_999e18` (after 10M seat) |
| HOT ETH | `~0.000132` (gas-constrained) |
| Adapter matched eUSD | `500_000_000e18` |
| Adapter cold / active | `150M` / `350M` |
| Adapter gUSD inventory | `10_000_000e18` |
| Adapter `loan.open` | **false** (self-loan frozen) |
| Landing eUSD | `0` |
| KingVault eUSD | `0` |
| Capacity mint / unlocked | `100T` / `0` |

## Live rails (selected)

| Piece | Address |
|--|--|
| RoutedCreditAdapter | `0x0fEBF2af32d482Df895fa48346E7EDFbA072Ed6b` |
| KengsLoanEngine | `0x357862c062838c901FDcb843F856A2D57c15f790` |
| KengsCoin | `0xA092B4718b4b8C56f1Bd4d4c65e03f89e93eABd7` |
| CrownBoundReservesGate | `0xab2856626BBd8E6fba9dB93783029eB973E8427F` |
| CrownZkCredit | `0x20B1513a137b9CB166E2cC15c405e842278E7D1A` |
| yRSS MetaMorpho | `0xF80C0529bD94C773844E459853CD91B9263dD525` |
| Morpho Blue | `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` |
| eUSD / gUSD | `0xE8aAD0…af8a` / `0x319A49…bc5d` |

Full nation table: `KENGSCOIN-NATION-RAILS.md`.

## Crown infra (this build)

| Piece | Address |
|--|--|
| SovereignCreditEngine | `0xC39a8B1153220f9D60b5a496D705076C2303B123` |
| DeskPnLLedger | `0xe6f81e46434f46C9DF875C40cd893924f995d3D6` |

## Gaps before wealth (honest)

1. **No external borrower funded yet** — nation loan inventory not seated; credit engine live but unseated / no named borrower.
2. **Landing USDC / redeemable cash path** still the scarce asset; eUSD/gUSD inventory is not USDC.
3. **Gas on HOT** too low for large multi-tx ops without a top-up.
4. **Identity B desk** ledger is live; searchers / Uni v4 hooks / solvers are not built yet.
