#!/usr/bin/env python3
"""Build a 0x multi-fee swap request. CTR is the fee recipient. Does not sell ELE."""
import json
import os
import urllib.parse
import urllib.request

CTR = "0xA1aFcb46a64C9173519180458C1cF302179c832a"
USDC = "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
WETH = "0x4200000000000000000000000000000000000006"


def request_params(sell_amount: str) -> dict:
    return {
        "chainId": "8453",
        "sellToken": WETH,
        "buyToken": USDC,
        "sellAmount": sell_amount,
        "swapFeeRecipient": CTR,
        "swapFeeBps": "30",
        "swapFeeToken": USDC,
    }


def main():
    params = request_params("1000000000000000")
    key = os.environ.get("ZEROX_API_KEY", "")
    url = "https://api.0x.org/swap/allowance-holder/price?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"0x-version": "v2", "0x-api-key": key})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            body = r.read().decode()
            print(json.dumps({"status": r.status, "ctr": CTR, "body": json.loads(body)}, indent=2)[:1500])
    except Exception as e:
        print(json.dumps({"status": "BLOCKED", "reason": str(e), "ctr": CTR, "params": params}))


if __name__ == "__main__":
    main()
