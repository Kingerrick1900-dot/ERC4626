# Base fortress evidence

**Time:** 2026-12-22 · America/Los_Angeles  
**Polygon:** held. No first verified paid Base crossing yet.

## Live deploys

| Contract | Address | Tx |
|--|--|--|
| CrownSignedToll | `0xD1831dA32Ca8D955C7f6B4F31B34a1f2ae3e75f8` | `0x9b72f3352c1d3f0ac6dd84fc1e90e1e60e55db54a0d5ec36ab3590f79ef6c4eb` |
| LaunchFeeHook | `0x4894410e4dcBBD7449746E81AfF26Feb07f39897` | `0xf75fc0ddff667c55bbfe5261acf129cfc265e44e36fd71885123c270efb99b5a` |

CTR / KingVault: `0xA1aFcb46a64C9173519180458C1cF302179c832a`

## Quote machine

Local API proved:

- Borrow quote `$100` gross → fee `0.25` → net `99.75` → repayment obligation `$100` → recipient CTR
- Unpaid `/v1/borrow-quote` returns **HTTP 402** with `payTo` = CTR and price `20000` USDC raw units
- x402 manifest lists **20** paid endpoints
- MCP tools: `crown_quote`, `crown_paid_bundle`

## Receipts

| Item | Value |
|--|--|
| External paid crossings | **0** |
| CTR USDC | `36` units (prior micro fee rail, not a new signed toll) |
| DeskPnL new toll entries | **0** |
| Internal HOT→CTR tolls | **0** (rejected by design) |

LI.FI portal integrator id: not registered in this environment.  
Relay app id: not registered.  
CDP Bazaar public listing: pending a public HTTPS host. Local x402 manifest is live.

## Lane action

Zero paid calls: keep price and 402 format; listing waits on a public host.  
Zero Morpho crossings: distribution, not a kill.  
Polygon stays closed.
