# KengsCoin nation rails

**Mode:** BUILD · local tests · no live broadcast in this change  
**Order:** King handoff — grants and loans, gUSD bridge, passport, fiat rail, oil rail.

## Live anchors (Base)

| Piece | Address |
|--|--|
| eUSD | `0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a` |
| gUSD | `0x319A49BB274A826F889C6e7221FA82f24ac8bc5d` |
| CrownAmericaCapacity | `0x221687c413CBEB9B6EF0F33C63a5e77De859b17e` |
| HOT / King owner | `0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1` |
| KingVault | `0xA1aFcb46a64C9173519180458C1cF302179c832a` |

Capacity live: `mintCapacity` = 100T, `unlockedCapacity` = 0. `setCapacity` is the King dial.

## Built

| Module | File |
|--|--|
| KengsCoin | `src/KengsCoin.sol` |
| eUSD/gUSD bridge, counted inside cap | `src/CrownGusdBridge.sol` |
| Capacity source matching live dial | `src/CrownAmericaCapacity.sol` |
| yKGV reputation | `src/YkgvRegistry.sol` |
| Grant engine | `src/KengsGrantEngine.sol` |
| Loan engine | `src/KengsLoanEngine.sol` |
| Passport | `src/CrownPassportNative.sol` |
| 3-year CPI / rate module | `src/KengsAdjustable.sol` |
| Bank redemption | `src/KengsFiatRail.sol` |
| Oil priced in gUSD | `src/KengsOilRail.sol` |
| Deploy | `script/DeployKengsNation.s.sol` |

## Execution record

- Base fork flash-bound attest: **PASS** on `https://base-rpc.publicnode.com`. Morpho USDC idle covered $700k. HOT USDC net-zero. Landing unchanged without credit fill.
- Base fork nation deploy as HOT: **PASS**. Live eUSD supply counted inside cap: `14381900029093060145028853346`.
- Base mainnet broadcast: **not sent**. `PRIVATE_KEY` is not in this environment.
- First grant or loan: **not issued**. No recipient named, and grant/loan inventory is not seated.

## Deploy (when King orders broadcast)

```bash
cd king-pod
forge script script/DeployKengsNation.s.sol:DeployKengsNation --rpc-url $BASE_RPC --broadcast
```

Grants pay from KengsCoin inventory funded after a tranche is opened. Loans pay from eUSD/gUSD inventory seated on the loan engine.
