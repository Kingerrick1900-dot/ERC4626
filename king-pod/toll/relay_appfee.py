#!/usr/bin/env python3
"""Relay app-fee price. 30 bps to CTR. Does not execute a swap."""
import json
import urllib.request

CTR = "0xA1aFcb46a64C9173519180458C1cF302179c832a"
body = {
    "user": "0x6708e21113922ED588bBCcAA5ef756BEcBb2a7d1",
    "originChainId": 8453,
    "destinationChainId": 8453,
    "originCurrency": "0x4200000000000000000000000000000000000006",
    "destinationCurrency": "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913",
    "amount": "1000000000000000",
    "tradeType": "EXACT_INPUT",
    "appFees": [{"recipient": CTR, "fee": "30"}],
}
req = urllib.request.Request(
    "https://api.relay.link/price",
    data=json.dumps(body).encode(),
    headers={"content-type": "application/json"},
)
with urllib.request.urlopen(req, timeout=20) as r:
    data = json.loads(r.read().decode())
app = data.get("fees", {}).get("app", {})
print(json.dumps({
    "http": r.status,
    "ctr": CTR,
    "appFeeAmount": app.get("amount"),
    "appFeeUsd": app.get("amountUsd"),
    "recipientEchoed": CTR.lower() in json.dumps(data).lower(),
}, indent=2))
