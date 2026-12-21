import os
import tempfile
import unittest
from pathlib import Path

os.environ["KINGDOM_OFFLINE"] = "1"

from kingdom.agent import CrownKingAgent
from kingdom.runtime import Runtime, make_tx
from kingdom.traps import TRAPS, simulate_all
from kingdom.zk import verify_public


class Acceptance(unittest.TestCase):
    def test_offline_grant_loan_fee_export_restore(self):
        rt = Runtime()
        user = "0x" + "ab" * 20
        borrower = "0x" + "cd" * 20
        rt.apply(make_tx(rt, "GRANT", {"to": user, "kind": "family", "stage": 0}))
        rt.apply(make_tx(rt, "LOAN_OPEN", {"borrower": borrower, "kind": "sovereign", "principal": 5 * 10**18, "asset": "gUSD"}))
        fee = rt.apply(make_tx(rt, "FEE", {"payer": rt.state["king"], "amount": 1000, "operatingCost": 100, "asset": "eUSD"}))
        self.assertEqual(fee["public"]["split"]["reserves"], 450)
        self.assertEqual(rt.state["accounts"][user]["eUSD"], 25_000 * 10**18)

        blob = rt.export_sealed(b"seal-one")
        plain = rt.export_plain()
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "kingdom.seal"
            path.write_bytes(blob)
            restored = Runtime.restore_sealed(path.read_bytes(), b"seal-one")
        self.assertEqual(restored.export_plain(), plain)
        self.assertEqual(restored.root(), rt.root())
        self.assertEqual(restored.state["height"], 3)

    def test_self_loan_frozen_and_no_seizure(self):
        rt = Runtime()
        with self.assertRaises(ValueError):
            rt.apply(make_tx(rt, "LOAN_OPEN", {"borrower": rt.state["king"], "kind": "micro", "principal": 10**18}))
        rt.apply(make_tx(rt, "LOAN_OPEN", {"borrower": "0x" + "11" * 20, "kind": "micro", "principal": 10**18}))
        for _ in range(3):
            rec = rt.apply(make_tx(rt, "LOAN_MISS", {"id": "1"}))
        self.assertTrue(rec["public"]["paused"])
        self.assertFalse(rec["public"]["seizure"])

    def test_zk_receipt_hides_balance(self):
        rt = Runtime()
        rec = rt.apply(
            make_tx(
                rt,
                "SOLVENCY",
                {"privateBalance": 900, "threshold": 700, "salt": "aa" * 16},
            )
        )
        pub = rec["public"]
        self.assertFalse(pub["revealedBalance"])
        self.assertNotIn("privateBalance", pub)
        self.assertTrue(verify_public(pub["zk"], bytes.fromhex(pub["salt"])))
        self.assertTrue(pub["zk"]["ok"])

    def test_border_and_nine_traps_simulation(self):
        rt = Runtime()
        # seed USDC native accounting for border demo
        rt.state["accounts"][rt.state["king"]]["USDC"] = 1_000_000
        rec = rt.apply(
            make_tx(
                rt,
                "BORDER",
                {
                    "fromAsset": "USDC",
                    "toAsset": "eUSD",
                    "amount": 100_000,
                    "rateNum": 10**18,
                    "rateDen": 1,
                    "spreadBps": 10,
                    "payer": rt.state["king"],
                },
            )
        )
        self.assertEqual(rec["public"]["receipt"], "CTR")
        self.assertGreater(rec["public"]["spread"], 0)
        sims = simulate_all({n: {"gross": 100, "gas": 10} for n in TRAPS})
        self.assertEqual(len(sims), 9)
        self.assertTrue(all(s["mode"] == "simulation" and s["execute"] is False for s in sims))
        report = CrownKingAgent(rt).loop({n: {"gross": 50, "gas": 5} for n in TRAPS})
        self.assertEqual(report["realizedNet"], 0)
        self.assertIsNone(report["split"])

    def test_capacity_labeled(self):
        rt = Runtime()
        rec = rt.apply(make_tx(rt, "CREDIT_SEAT", {"amount": 1000}))
        self.assertEqual(rec["public"]["label"], "native-inventory-not-cash")
        self.assertEqual(rec["public"]["capacity"]["unit"], "capacity")
        self.assertEqual(rec["public"]["capacity"]["cash"], 0)


if __name__ == "__main__":
    unittest.main()
