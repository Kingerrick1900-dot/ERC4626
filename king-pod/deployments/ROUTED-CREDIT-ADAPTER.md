# RoutedCreditAdapter

Seats one eUSD pile from HOT. 30% stays cold, 70% is active accounting. That active figure is eUSD inventory, not USDC.

The $10M self-loan pays KingVault in gUSD only after gUSD inventory is seated on the adapter. Interest is 2% fixed for 90 days.

Deploy script: `script/DeployRoutedCredit.s.sol`. Broadcast stays on the King's terminal. This environment does not store or sign the HOT key.

Target seat: `500_000_000e18` eUSD from HOT, which currently holds `3_000_000_000e18` eUSD and about `1_602_000_000e18` gUSD.
