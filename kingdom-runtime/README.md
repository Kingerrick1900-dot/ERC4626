# Portable Kingdom Blockchain

Offline-capable sovereign runtime. ETH is fuel. Native eUSD/gUSD/ELE accounting. Self-loan frozen.

```bash
cd kingdom-runtime
export KINGDOM_OFFLINE=1
python3 -m kingdom boot
bash scripts/accept-offline.sh
python3 -m unittest tests.test_acceptance -v
```

Encrypted state restores byte-for-byte. Capacity is labeled capacity. Border traps default to simulation. 50/30/20 waits for realized net.
