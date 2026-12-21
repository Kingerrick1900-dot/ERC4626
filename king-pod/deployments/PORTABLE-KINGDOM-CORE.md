# Portable Kingdom Blockchain — core acceptance

**Mode:** offline runtime built and proven locally.  
**Self-loan:** frozen. **Capacity:** labeled capacity. **Traps:** simulation.

## Acceptance

| Test | Result |
|--|--|
| Offline grant / loan / fee | PASS |
| Encrypted export + restore byte-for-byte | PASS · root `f97abefe…6888` |
| Self-loan rejected | PASS |
| 3 misses pause, no seizure | PASS |
| ZK solvency receipt hides balance | PASS |
| Border CTR quote + spread | PASS |
| Nine traps simulation, no live execute | PASS |
| Agent loop, realized net 0 in simulation | PASS |
| `KingdomStateAnchor` local test | PASS |

## Run

```bash
cd kingdom-runtime
KINGDOM_OFFLINE=1 bash scripts/accept-offline.sh
python3 -m unittest tests.test_acceptance -v
```

Docker is specified in `kingdom-runtime/Dockerfile`. This environment has no Docker daemon; the same boot/export/restore path ran as a local process with `KINGDOM_OFFLINE=1`.

## Anchor (Base)

| Piece | Value |
|--|--|
| KingdomStateAnchor | `0x61dB66fB718907cb13a9BA4C8Db01309DB718fA0` |
| Deploy | `0xb5f43085dc98a65c7b91ba77257086b40b99815d009b19bd1ffaa869ab2f064c` |
| Posted root | `0x361151a8a2b88487bc599d364c9d84a7ae93a018694392ba7645fb3fba3d0d9e` |
| Receipt root | `0x8abef132b2707b7daba68753d688235b27732455f41f353e77354b5d28f6e594` |
| Height | `2` |
| Anchor tx | `0x763268ab663d94d514bf29e58895cc5b2b4612c4df8e4b68e3a7f1832556feb2` |
| External verify | `true` |

Private treasury stayed off-chain. The posted objects are roots only.

$100k net external revenue remains the **scale** switch, not the compile switch.
