# RoutedCreditAdapter

Seats one eUSD pile from HOT. 30% stays cold, 70% is active accounting. That active figure is eUSD inventory, not USDC.

The $10M self-loan pays KingVault in gUSD only after gUSD inventory is seated on the adapter. Interest is 2% fixed for 90 days.

**Self-loan: FROZEN by King order. Do not call `openSelfLoan` until unfrozen.**

## Live (Base)

| Piece | Address / value |
|--|--|
| RoutedCreditAdapter | `0x0fEBF2af32d482Df895fa48346E7EDFbA072Ed6b` |
| Owner (HOT) | `0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1` |
| eUSD | `0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a` |
| gUSD | `0x319A49BB274A826F889C6e7221FA82f24ac8bc5d` |
| KingVault | `0xA1aFcb46a64C9173519180458C1cF302179c832a` |

## Seated

| Field | Amount |
|--|--|
| matchedEusd | `500_000_000e18` |
| coldEusd (30%) | `150_000_000e18` |
| activeEusd (70%) | `350_000_000e18` |
| gusdInventory | `10_000_000e18` |
| loan.open | `false` (frozen) |

## Broadcast hashes

| Step | Tx |
|--|--|
| Deploy | `0x7495815ae27e554a1994f03608def2498fa2cf251c2b46d3561c490ff1dfd469` |
| Approve eUSD 500M | `0xecbe6fc7ead604d952d8ddf7d72c7ae2e61e92b2552403e52e7319842800b3cd` |
| seatMatched 500M | `0xc67fd99b4840a5997850fcabc7a50d54963bf1fb4a10e0e4fd373cd8fbbdfe3f` |
| Approve gUSD 10M | `0x52e8f9148f03fb40a3ebf1850b7311b83a12ba234b9d8a2f131be98970fc551a` |
| seatGusd 10M | `0x252eb434aaa563cac4ce137846a9007605c5cb1b41938ec54d814e64103b3f56` |
| openSelfLoan | **not sent — frozen** |

Deploy script: `script/DeployRoutedCredit.s.sol`.
