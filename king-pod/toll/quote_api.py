#!/usr/bin/env python3
"""Crown Swap/Bridge/Borrow quote API. Fee is inside the quote. CTR is the recipient.

Does not settle. Settlement is CrownSignedToll.settle after the payer signs.
"""
from __future__ import annotations

import json
import os
import subprocess
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CTR = "0xA1aFcb46a64C9173519180458C1cF302179c832a"
USDC = "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
CHAIN = 8453
FEES = {"swap": 30, "bridge": 40, "earn": 10, "borrow": 25}
LANE = {"swap": 1, "bridge": 2, "earn": 3, "borrow": 4}

PAID = {
    "/v1/gas": 5000,
    "/v1/wallet-balance": 5000,
    "/v1/token-risk": 10000,
    "/v1/liquidity-depth": 10000,
    "/v1/liquidation-distance": 15000,
    "/v1/borrow-quote": 20000,
    "/v1/passport": 10000,
    "/v1/reserve-proof": 15000,
    "/v1/oracle": 10000,
    "/v1/capacity": 5000,
    "/v1/terms": 5000,
    "/v1/toll-preview": 5000,
    "/v1/pool-depth": 10000,
    "/v1/nonce": 5000,
    "/v1/receipt": 10000,
    "/v1/observatory": 10000,
    "/v1/health-factor": 15000,
    "/v1/fee-schedule": 5000,
    "/v1/agent-quote": 20000,
    "/v1/bundle": 20000,
}


def preview(lane: str, gross: int) -> dict:
    bps = FEES[lane]
    fee = gross * bps // 10_000
    out = {
        "lane": lane,
        "gross": str(gross),
        "feeBps": bps,
        "fee": str(fee),
        "net": str(gross - fee),
        "recipient": CTR,
        "asset": USDC,
        "chainId": CHAIN,
        "deadline": int(time.time()) + 600,
        "disclosure": "Fee is included in this quote. Sign only if fee and net match.",
    }
    if lane == "borrow":
        out["grossBorrow"] = str(gross)
        out["fee"] = str(fee)
        out["netReceived"] = str(gross - fee)
        out["repaymentObligation"] = str(gross)
        out["note"] = "Morpho-style referral: debt stays on gross; wallet receives net."
    return out


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body, headers=None):
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("content-type", "application/json")
        self.send_header("access-control-allow-origin", "*")
        if headers:
            for k, v in headers.items():
                self.send_header(k, v)
        self.send_header("content-length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path in ("/health", "/"):
            return self._send(200, {"ok": True, "service": "crown-toll", "chainId": CHAIN})
        if path == "/.well-known/x402":
            return self._send(200, manifest())
        if path == "/mcp/tools":
            return self._send(200, mcp_tools())
        if path == "/v1/sample":
            return self._send(200, {"sample": True, "endpoints": list(PAID)[:3], "note": "free sample"})
        if path == "/v1/quote":
            return self._send(200, preview("swap", 100_000_000000))
        if path in PAID:
            # Free sample on first header absence is NOT full data. Paid path returns 402.
            if self.headers.get("x-crown-sample") == "1":
                return self._send(200, {"sample": True, "path": path, "paid": False})
            price = PAID[path]
            terms = {
                "x402Version": 2,
                "error": "Payment required",
                "resource": {
                    "url": path,
                    "description": "Crown Base paid data. Fee settles in USDC to CTR.",
                    "mimeType": "application/json",
                    "serviceName": "Crown Toll",
                    "tags": ["base", "crown", "usdc"],
                },
                "accepts": [
                    {
                        "scheme": "exact",
                        "network": "eip155:8453",
                        "maxAmountRequired": str(price),
                        "asset": USDC,
                        "payTo": CTR,
                        "resource": path,
                        "description": "Crown paid agent data",
                        "mimeType": "application/json",
                        "maxTimeoutSeconds": 60,
                        "extra": {"name": "USD Coin", "version": "2"},
                    }
                ],
                "extensions": {
                    "bazaar": {
                        "info": {
                            "input": {"type": "http", "method": "GET"},
                            "output": {"type": "json", "example": {"ok": True, "path": path}},
                        },
                        "schema": {
                            "$schema": "https://json-schema.org/draft/2020-12/schema",
                            "type": "object",
                            "properties": {
                                "input": {
                                    "type": "object",
                                    "properties": {
                                        "type": {"type": "string", "const": "http"},
                                        "method": {"type": "string", "enum": ["GET"]},
                                    },
                                    "required": ["type", "method"],
                                },
                                "output": {"type": "object"},
                            },
                            "required": ["input"],
                        },
                    }
                },
            }
            return self._send(402, terms, {"payment-required": "x402"})
        return self._send(404, {"error": "not found"})

    def do_POST(self):
        n = int(self.headers.get("content-length", "0"))
        body = json.loads(self.rfile.read(n) or b"{}")
        if self.path == "/v1/quote":
            lane = body.get("lane", "swap")
            gross = int(body.get("gross", "0"))
            if lane not in FEES or gross <= 0:
                return self._send(400, {"error": "bad quote"})
            return self._send(200, preview(lane, gross))
        return self._send(404, {"error": "not found"})

    def log_message(self, fmt, *args):
        return


def manifest():
    return {
        "x402Version": 1,
        "kind": "resource-server",
        "name": "Crown Base toll and data",
        "network": "eip155:8453",
        "payTo": CTR,
        "asset": USDC,
        "resources": [{"path": p, "priceUsdcRaw": PAID[p], "method": "GET"} for p in PAID],
        "listing": ["mcp", "x402-manifest", "cdp-bazaar-pending-public-host"],
    }


def mcp_tools():
    return {
        "tools": [
            {
                "name": "crown_quote",
                "description": "Signed fee-in-quote for swap, bridge, earn, or borrow. CTR receives the toll.",
                "input": {"lane": "swap|bridge|earn|borrow", "gross": "integer token units"},
            },
            {
                "name": "crown_paid_bundle",
                "description": "x402 paid data bundle. Free sample at /v1/sample.",
                "price": "0.005-0.02 USDC",
            },
        ]
    }


def main():
    port = int(os.environ.get("CROWN_TOLL_PORT", "8402"))
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()


if __name__ == "__main__":
    main()
