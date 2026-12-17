# SovereignCreditEngine + DeskPnLLedger

**Mode:** LIVE on Base · tests green  
**Identity:** A foundation + B realized-PnL arm  
**Self-loan:** frozen (`selfLoanFrozen = true`); circular counterparties rejected

## Live (Base)

| Contract | Address |
|--|--|
| SovereignCreditEngine | `0xC39a8B1153220f9D60b5a496D705076C2303B123` |
| DeskPnLLedger | `0xe6f81e46434f46C9DF875C40cd893924f995d3D6` |
| feeSink / treasury | KingVault `0xA1aFcb46a64C9173519180458C1cF302179c832a` |
| asset | eUSD `0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a` |

Deploy txs: engine `0x85ee170a…68ac` · desk `0x53a876cd…7615` · `setLimits` `0x4a8dd32f…76aa`

## Contracts

| Contract | Purpose |
|--|--|
| `SovereignCreditEngine` | Seat/redeem real asset liquidity; open external credit lines; origination fee + interest spread → `feeSink` |
| `DeskPnLLedger` | Book only tokenized realized profits (arb, liquidation, fees); sweep to treasury |

## Economics

- Origination fee default **50 bps** of principal → KingVault
- Funding rate (Crown cost of funds) vs borrower rate → **spread** on interest repayments → KingVault
- Utilization cap default **70%**
- Max line configurable; idle liquidity always redeemable by owner
- Desk entries require `transferFrom` of real tokens — no synthetic marks

## Anti-patterns enforced

| Pattern | Behavior |
|--|--|
| Borrower = owner / engine / feeSink | revert `Frozen` or `Circular` |
| Withdraw more than idle | revert `Funds` |
| Over-utilization | revert `Util` |
| Desk post amount 0 | revert `Bad` |
| Desk post by stranger | revert `Auth` |

## Local prove

```bash
cd king-pod
forge test --match-contract SovereignCreditEngineTest -vv
```

## Live deploy (King arms)

```bash
PRIVATE_KEY=… forge script script/DeployCrownInfra.s.sol:DeployCrownInfra \
  --rpc-url https://mainnet.base.org --broadcast --legacy
```

Constants: HOT, eUSD, KingVault — see script.
