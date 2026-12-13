# Seed dust and Morpho-depth proof

**Mode:** authorized sequence · fork executed · mainnet unsigned

## Live inputs (Base)

| Item | Value |
|--|--|
| HOT USDC | **327861** raw = **$0.327861** |
| HOT WETH | **146374264664813** wei |
| HOT cbBTC | **401** raw |
| Landing USDC before | **0** |
| Morpho USDC | **~$204.40M** |
| Credit USDC | **0** |

## Fork result

`test_seed_dust_then_fire_morpho_depth_proof` **PASS**

- Dust seated on Landing: $0.327861 USDC plus WETH and cbBTC dust
- `fireLive(204_000_000e6)` attested
- Landing delta from the flash: **0**
- `maxBorrow` after proof: **0** because credit inventory is **0**
- Gas used on fork: **642331**

## Mainnet

Not broadcast. `PRIVATE_KEY` is absent. The cited hash `a1565aa6…b758` is not a Base transaction on the public RPC.

A max attest raises the receipt. Credit still cannot draw until USDC is supplied to `CrownZkCredit`.
