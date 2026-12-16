# KengsCoin nation rails

**Mode:** LIVE on Base · owner = HOT  
**Self-loan on RoutedCreditAdapter:** FROZEN (not opened).

## Live anchors (Base)

| Piece | Address |
|--|--|
| eUSD | `0xE8aAD0DDdB2E856183C8417654bfBF9e507Caf8a` |
| gUSD | `0x319A49BB274A826F889C6e7221FA82f24ac8bc5d` |
| CrownAmericaCapacity | `0x221687c413CBEB9B6EF0F33C63a5e77De859b17e` |
| HOT / King owner | `0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1` |
| KingVault | `0xA1aFcb46a64C9173519180458C1cF302179c832a` |
| RoutedCreditAdapter | `0x0fEBF2af32d482Df895fa48346E7EDFbA072Ed6b` |

Capacity live: `mintCapacity` = 100T, `unlockedCapacity` = 0. `setCapacity` is the King dial.

## Live nation deploy

| Module | Address |
|--|--|
| KengsCoin | `0xA092B4718b4b8C56f1Bd4d4c65e03f89e93eABd7` |
| CrownGusdBridge | `0x9b4836Fe9736cfaA3352Deb48690AE8037d5F1f3` |
| YkgvRegistry | `0xDF927C60ECad6ff26D01d898c5B9447a7324C054` |
| KengsAdjustable | `0xe01603e42a041B5bC0597153444b4EBe0c523bEb` |
| KengsGrantEngine | `0xf747EDb1fA94C0817E5Ab4Ca18330b0D61f8E322` |
| KengsLoanEngine | `0x357862c062838c901FDcb843F856A2D57c15f790` |
| CrownPassportNative | `0x1bf2F5F7361A99B0Ccf6D01E6e4c2af5c2aCF59F` |
| KengsFiatRail | `0x3E4CD231143E4B527B3dE5105B39f4461C78b902` |
| KengsOilRail | `0xe80044e2F2b680538d718636dD340E7E5ba881Fb` |

Wiring: grants `setAdjust` → Adjustable; KengsCoin `minter(grants)=true`; loans `setAdjust` → Adjustable.

## Built (source)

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
| Routed credit | `src/RoutedCreditAdapter.sol` |

## Execution record

- Base fork flash-bound attest: **PASS**. Morpho USDC idle covered $700k. HOT USDC net-zero.
- Base fork nation deploy as HOT: **PASS**.
- Base mainnet nation broadcast: **DONE** (addresses above).
- RoutedCreditAdapter: **deployed + seatMatched 500M eUSD + seatGusd 10M**.
- `openSelfLoan`: **FROZEN — not called**.
- First grant or loan: **not issued**. No recipient named; grant/loan inventory not seated on nation engines.

## Deploy script

```bash
cd king-pod
forge script script/DeployKengsNation.s.sol:DeployKengsNation --rpc-url $BASE_RPC --broadcast
```

Grants pay from KengsCoin inventory funded after a tranche is opened. Loans pay from eUSD/gUSD inventory seated on the loan engine.
