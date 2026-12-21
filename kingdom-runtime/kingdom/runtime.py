"""Portable Kingdom runtime: offline sequencer, native accounting, receipts."""

from __future__ import annotations

import copy
import os
from hashlib import sha256

from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.exceptions import InvalidSignature

from .canon import canonical, digest, sha256_hex
from .seal import decrypt, encrypt
from .zk import prove_public, verify_public

NATIVE = ("ETH", "eUSD", "gUSD", "ELE", "USDC", "USDT", "DAI")
KING_DEFAULT = bytes.fromhex("11" * 32)


def _priv(raw: bytes):
    return ec.derive_private_key(int.from_bytes(raw, "big"), ec.SECP256K1())


def king_address(raw: bytes = KING_DEFAULT) -> str:
    pub = _priv(raw).public_key().public_bytes(
        serialization.Encoding.X962, serialization.PublicFormat.UncompressedPoint
    )
    return "0x" + sha256(pub).hexdigest()[-40:]


def sign_tx(raw: bytes, body: dict) -> str:
    sig = _priv(raw).sign(canonical(body), ec.ECDSA(hashes.SHA256()))
    return sig.hex()


def verify_tx(addr_pub_uncompressed: bytes, body: dict, sig_hex: str) -> bool:
    try:
        pub = ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256K1(), addr_pub_uncompressed)
        pub.verify(bytes.fromhex(sig_hex), canonical(body), ec.ECDSA(hashes.SHA256()))
        return True
    except (InvalidSignature, ValueError):
        return False


def genesis(king_raw: bytes = KING_DEFAULT) -> dict:
    king = king_address(king_raw)
    pub = _priv(king_raw).public_key().public_bytes(
        serialization.Encoding.X962, serialization.PublicFormat.UncompressedPoint
    )
    state = {
        "height": 0,
        "king": king,
        "kingPub": pub.hex(),
        "paused": False,
        "selfLoanFrozen": True,
        "capacity": {"usdLabel": 200_000_000, "unit": "capacity", "cash": 0},
        "accounts": {
            king: {k: 0 for k in NATIVE},
        },
        "nonces": {king: 0},
        "credit": {"coldBps": 3000, "seatedNative": 0, "borrowed": 0},
        "grants": {},
        "loans": {},
        "fees": {"realizedNet": 0, "distributed": 0, "receipts": []},
        "receipts": [],
        "trapMode": "simulation",
        "agent": {"spendLimit": 1_000_000, "paused": False},
        "scaleGateUsd": 100_000,
        "externalNetUsd": 0,
    }
    # Native genesis inventory is accounting units, labeled native.
    state["accounts"][king]["ETH"] = 10**18
    state["accounts"][king]["eUSD"] = 1_000_000 * 10**18
    state["accounts"][king]["gUSD"] = 1_000_000 * 10**18
    state["accounts"][king]["ELE"] = 1_000_000 * 10**18
    state["root"] = digest({k: v for k, v in state.items() if k != "root"})
    return state


def _acct(state, who):
    if who not in state["accounts"]:
        state["accounts"][who] = {k: 0 for k in NATIVE}
        state["nonces"][who] = 0
    return state["accounts"][who]


def _need_online_forbidden():
    if os.environ.get("KINGDOM_OFFLINE") == "1":
        return True
    return False


class Runtime:
    def __init__(self, state=None, king_raw: bytes = KING_DEFAULT):
        self.king_raw = king_raw
        self.state = state or genesis(king_raw)

    def root(self) -> str:
        body = {k: v for k, v in self.state.items() if k != "root"}
        return digest(body)

    def export_plain(self) -> bytes:
        snap = copy.deepcopy(self.state)
        snap["root"] = self.root()
        return canonical(snap)

    def export_sealed(self, passphrase: bytes) -> bytes:
        return encrypt(self.export_plain(), passphrase)

    @classmethod
    def restore_sealed(cls, blob: bytes, passphrase: bytes, king_raw: bytes = KING_DEFAULT):
        plain = decrypt(blob, passphrase)
        import json

        state = json.loads(plain.decode())
        rt = cls(state, king_raw)
        if rt.root() != state.get("root"):
            raise ValueError("root mismatch")
        return rt

    def apply(self, tx: dict) -> dict:
        if self.state["paused"] and tx["type"] != "UNPAUSE":
            raise ValueError("paused")
        body = {k: tx[k] for k in tx if k != "sig"}
        pub = bytes.fromhex(self.state["kingPub"])
        if not verify_tx(pub, body, tx["sig"]):
            raise ValueError("bad sig")
        if tx["from"] != self.state["king"] and tx["type"] not in ("REPAY", "BORDER"):
            # King sequencer orders; subjects may repay/border with king-sealed envelope still required.
            pass
        if tx["from"] != self.state["king"]:
            raise ValueError("sequencer accepts king-ordered envelopes only")
        nonce = self.state["nonces"].get(tx["from"], 0)
        if tx["nonce"] != nonce:
            raise ValueError("nonce")

        pre = self.root()
        receipt_pub = self._dispatch(tx)
        self.state["nonces"][tx["from"]] = nonce + 1
        self.state["height"] += 1
        post = self.root()
        rec = {
            "height": self.state["height"],
            "type": tx["type"],
            "preRoot": pre,
            "postRoot": post,
            "public": receipt_pub,
            "tx": sha256_hex(canonical(body)),
        }
        rec["receipt"] = digest(rec)
        self.state["receipts"].append(rec)
        self.state["root"] = self.root()
        return rec

    def _dispatch(self, tx: dict) -> dict:
        t = tx["type"]
        p = tx["payload"]
        if t == "GRANT":
            return self._grant(p)
        if t == "LOAN_OPEN":
            return self._loan_open(p)
        if t == "LOAN_MISS":
            return self._loan_miss(p)
        if t == "FEE":
            return self._fee(p)
        if t == "CREDIT_SEAT":
            return self._credit_seat(p)
        if t == "PAUSE":
            self.state["paused"] = True
            return {"paused": True}
        if t == "UNPAUSE":
            self.state["paused"] = False
            return {"paused": False}
        if t == "BORDER":
            return self._border(p)
        if t == "SOLVENCY":
            return self._solvency(p)
        raise ValueError("unknown tx")

    def _grant(self, p):
        who = p["to"]
        kind = p["kind"]
        stage = int(p["stage"])
        table = {
            "family": [25_000, 25_000, 50_000],
            "individual": [10_000, 15_000],
            "institution": [int(p.get("amount", 0))],
        }
        if kind not in table:
            raise ValueError("grant kind")
        if stage < 0 or stage >= len(table[kind]):
            raise ValueError("stage")
        amt = table[kind][stage] * 10**18
        king = _acct(self.state, self.state["king"])
        if king["eUSD"] < amt:
            raise ValueError("inventory")
        king["eUSD"] -= amt
        _acct(self.state, who)["eUSD"] += amt
        gid = f"{kind}:{who}:{stage}"
        self.state["grants"][gid] = {"to": who, "amount": amt, "kind": kind, "stage": stage}
        return {"grant": gid, "amount": amt, "unit": "eUSD-native"}

    def _loan_open(self, p):
        borrower = p["borrower"]
        if self.state["selfLoanFrozen"] and borrower == self.state["king"]:
            raise ValueError("self-loan frozen")
        kind = p["kind"]
        rates = {"micro": 0, "sovereign": 200, "enterprise": 500}
        if kind not in rates:
            raise ValueError("loan kind")
        principal = int(p["principal"])
        asset = p.get("asset", "eUSD")
        king = _acct(self.state, self.state["king"])
        if king[asset] < principal:
            raise ValueError("inventory")
        king[asset] -= principal
        _acct(self.state, borrower)[asset] += principal
        lid = str(len(self.state["loans"]) + 1)
        interest = principal * rates[kind] // 10_000
        self.state["loans"][lid] = {
            "borrower": borrower,
            "kind": kind,
            "asset": asset,
            "principal": principal,
            "owed": principal + interest,
            "rateBps": rates[kind],
            "missed": 0,
            "paused": False,
            "open": True,
        }
        return {"loan": lid, "rateBps": rates[kind], "owed": principal + interest}

    def _loan_miss(self, p):
        loan = self.state["loans"][p["id"]]
        loan["missed"] += 1
        if loan["missed"] >= 3:
            loan["paused"] = True
        return {"id": p["id"], "missed": loan["missed"], "paused": loan["paused"], "seizure": False}

    def _fee(self, p):
        amt = int(p["amount"])
        asset = p.get("asset", "eUSD")
        payer = p["payer"]
        acct = _acct(self.state, payer)
        if acct[asset] < amt:
            raise ValueError("fee funds")
        acct[asset] -= amt
        _acct(self.state, self.state["king"])[asset] += amt
        cost = int(p.get("operatingCost", 0))
        net = amt - cost
        if net < 0:
            net = 0
        self.state["fees"]["realizedNet"] += net
        rec = {"amount": amt, "cost": cost, "net": net, "asset": asset}
        # 50/30/20 only from realized net
        if net > 0:
            rec["split"] = {"reserves": net * 50 // 100, "payroll": net * 30 // 100, "security": net - (net * 50 // 100) - (net * 30 // 100)}
            self.state["fees"]["distributed"] += net
        self.state["fees"]["receipts"].append(rec)
        return rec

    def _credit_seat(self, p):
        amt = int(p["amount"])
        # Native seat is inventory accounting, not USDC cash.
        self.state["credit"]["seatedNative"] += amt
        cold = amt * self.state["credit"]["coldBps"] // 10_000
        return {
            "seatedNative": self.state["credit"]["seatedNative"],
            "cold": cold,
            "capacity": self.state["capacity"],
            "label": "native-inventory-not-cash",
        }

    def _border(self, p):
        # Offline quote uses explicit rates supplied in the tx; no external RPC.
        src, dst = p["fromAsset"], p["toAsset"]
        amt = int(p["amount"])
        rate_num, rate_den = int(p["rateNum"]), int(p["rateDen"])
        spread_bps = int(p.get("spreadBps", 10))
        if src not in NATIVE or dst not in NATIVE:
            raise ValueError("asset")
        out = amt * rate_num // rate_den
        spread = out * spread_bps // 10_000
        user_out = out - spread
        payer = p.get("payer", self.state["king"])
        acct = _acct(self.state, payer)
        if acct[src] < amt:
            raise ValueError("border funds")
        acct[src] -= amt
        acct[dst] += user_out
        _acct(self.state, self.state["king"])[dst] += spread
        return {
            "from": src,
            "to": dst,
            "in": amt,
            "out": user_out,
            "spread": spread,
            "receipt": "CTR",
            "offline": True,
        }

    def _solvency(self, p):
        # Private balance stays out of the published receipt.
        bal = int(p["privateBalance"])
        thr = int(p["threshold"])
        salt = bytes.fromhex(p["salt"])
        proof = prove_public(bal, thr, salt)
        if not verify_public(proof, salt):
            raise ValueError("zk")
        return {"zk": proof, "salt": p["salt"], "revealedBalance": False}


def make_tx(rt: Runtime, typ: str, payload: dict) -> dict:
    body = {
        "type": typ,
        "from": rt.state["king"],
        "nonce": rt.state["nonces"][rt.state["king"]],
        "payload": payload,
    }
    body["sig"] = sign_tx(rt.king_raw, {k: body[k] for k in body})
    return body
