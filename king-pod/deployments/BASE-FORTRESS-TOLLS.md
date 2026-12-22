# Base fortress — signed tolls

**Order:** execute Base now. Polygon only after one verified paid Base crossing.  
**Doctrine:** fee-in-quote. CTR receives. Internal crossings do not count. No race lanes.

## Live

| Contract | Address |
|--|--|
| CrownSignedToll | `0xD1831dA32Ca8D955C7f6B4F31B34a1f2ae3e75f8` |
| LaunchFeeHook | `0x4894410e4dcBBD7449746E81AfF26Feb07f39897` |

## Built

| Piece | Path |
|--|--|
| Signed toll settler | `src/CrownSignedToll.sol` |
| Creator 5/95 splitter | `src/LaunchFeeHook.sol` |
| Quote API + x402 + MCP | `toll/quote_api.py` |
| Tests | `test/CrownSignedToll.t.sol` |

## Fee schedule

| Lane | Fee | Recipient |
|--|--|--|
| Swap | 30 bps | KingVault CTR `0xA1aF…832a` |
| Bridge | 40 bps | CTR |
| Morpho earn | 10 bps | CTR |
| Morpho borrow | 25 bps | CTR |
| Launch fee | 5% platform / 95% creator | CTR / creator |
| x402 call | $0.005–$0.02 | CTR |

LI.FI live integrator fee needs a portal integrator id and fee wallet. Quote adapter is ready; portal registration is not claimed.

Relay app fees need a Relay app id. Not claimed live.

## Parked

- Aerodrome voter lane: parked until CTR bankroll can lock AERO.
- Polygon rail: held until first verified Base paid crossing.
- Scroll: monitor only. Zero deploy.
- Uniswap v4 pool hook address mining: not deployed. `LaunchFeeHook` is the 5/95 splitter.

## Evidence rule

A Base receipt counts only when an external payer signs the quote and CTR balance rises. HOT or KingVault paying CTR is internal and does not count.
