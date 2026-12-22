# ELE Lock Law

Builder confirmation:

ELE stays locked in the Reserve Vault—never sold, never spent. Elephant Stamp spins from it and circulates. All fees settle in USDC/ETH to CTR.

## Live check

| Item | Result |
|--|--|
| `0x50639C42E2FFDEC4F68FB468968a55b3Af944583` symbol | `RSS` (not ELE) |
| ELE ERC-20 identified on Base | no |
| Vault seat of ELE | not executed — no ELE token confirmed |
| Sell path opened | none |

`EleReserveVault` has `seat`, `spinStamp`, and `allocateCollateral`. `sell` reverts `Locked`.

RSS was not seated as ELE.
