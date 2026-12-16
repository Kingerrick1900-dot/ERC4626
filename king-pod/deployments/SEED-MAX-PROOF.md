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

Broadcast live from HOT.

| Step | Tx | Result |
|--|--|--|
| Seed USDC dust to Landing | `0x0329d31256efdd8eaf1a8dee4930b760a698a5cdd752fc1a1c41c7d5dc612d13` | success |
| Seed WETH dust to Landing | `0x741943e0f9148e795cd8954cad76fc1324b12dc85c3caefcbfb510b3e7989078` | success |
| Seed cbBTC dust to Landing | `0x8b60d021b1a204af676f65f6988c0931cc102f614da93380971473a76627d53e` | success |
| Approve flash | `0xde15906f05b47572cb72fadde0ef0474842a44e35211cc375382e2237371c883` | success |
| `fireLive(204_000_000e6)` | `0xc608d4c19c387c64ec44a90c9ae24fad092f523da8a3025e8fa47278ae9cc9b2` | success |

Post-fire: `isProven(hot)=true`, threshold `204000000000000`, Landing USDC `327861`, credit USDC `0`, `maxBorrow=0`.

A max attest raises the receipt. Credit still cannot draw until USDC is supplied to `CrownZkCredit`.
