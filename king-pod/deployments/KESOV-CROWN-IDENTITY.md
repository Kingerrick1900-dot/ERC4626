# KESOV Crown economic identity

**Decision:** Identity **A** is the foundation. Identity **B** is the profit arm.  
**Not competing as a memecoin.** The Crown owns financial machinery.

| Identity | Role |
|--|--|
| **A — Sovereign financial institution** | Credit infrastructure, redeemable liquidity, lending spreads, origination fees, treasury revenue |
| **B — Sovereign trading empire** | Arbitrage, liquidations, MEV searchers, market making, cross-chain solvers — booked only as realized PnL |

## What we refuse

- Manufactured trading volume
- Treating collateral / inventory as cash
- Circular borrowing to advertise inflated treasury wealth
- Exploiting users, oracle weaknesses, or contract vulnerabilities
- Self-loan on `RoutedCreditAdapter` until King unfreezes

Honest edge only: flash capital efficiency, permissionless arb, cross-venue discrepancies, liquidation incentives, ordering auctions, composable credit — **market inefficiencies, not users**.

## Order of attack

1. **Verify** live contracts and balances → `KESOV-LIVE-INVENTORY.md`
2. **Redeemable liquidity** → `SovereignCreditEngine.seatLiquidity` / `withdrawLiquidity`
3. **One profitable credit strategy** → open external lines; fees + spreads → KingVault
4. **Arb / liquidation research desk** → `DeskPnLLedger` (realized tokens only)
5. **Programmable liquidity** → Uniswap v4 hooks (next greenfield; not in this change)
6. **AI treasury intelligence** → propose / simulate / human-gated execute (next)
7. **Reinvest** net revenue into treasury reserves via desk sweep + feeSink

## Built + live

| Piece | File / address |
|--|--|
| Sovereign credit engine | `src/SovereignCreditEngine.sol` → `0xC39a8B1153220f9D60b5a496D705076C2303B123` |
| Desk realized-PnL ledger | `src/DeskPnLLedger.sol` → `0xe6f81e46434f46C9DF875C40cd893924f995d3D6` |
| Deploy | `script/DeployCrownInfra.s.sol` |
| Tests | `test/SovereignCreditEngine.t.sol` (7 pass) |

Liquidity not yet seated on the new engine — seat only redeemable eUSD when King names size. No external line opened yet (needs a named borrower).

## Revenue map (identifiable)

| Source | Where it lands |
|--|--|
| Origination fee | KingVault (`feeSink`) |
| Interest spread (borrower rate − funding rate) | KingVault |
| Arb / liquidation / solver profit | `DeskPnLLedger` → sweep → KingVault |
| yRSS MetaMorpho 10% fee | KingVault (existing) |

## Deploy (when King arms)

```bash
cd king-pod
forge script script/DeployCrownInfra.s.sol:DeployCrownInfra --rpc-url $BASE_RPC --broadcast
```

Seat only **real** eUSD the Crown can redeem. Open lines only to **external** borrowers. Self-loan remains frozen.
