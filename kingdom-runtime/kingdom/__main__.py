import argparse
import os
import sys
from pathlib import Path

from .runtime import Runtime, make_tx


def main(argv=None):
    p = argparse.ArgumentParser(prog="kingdom")
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("boot")
    e = sub.add_parser("export")
    e.add_argument("--out", required=True)
    e.add_argument("--pass", dest="pw", required=True)
    r = sub.add_parser("restore")
    r.add_argument("--in", dest="inp", required=True)
    r.add_argument("--pass", dest="pw", required=True)
    r.add_argument("--out-root", required=True)
    args = p.parse_args(argv)

    data = Path(os.environ.get("KINGDOM_HOME", "./.kingdom"))
    data.mkdir(parents=True, exist_ok=True)
    state_path = data / "state.bin"
    pw = os.environ.get("KINGDOM_SEAL", "kingdom-dev-seal").encode()

    if args.cmd == "boot":
        rt = Runtime()
        # native grant + loan + fee, offline
        rt.apply(make_tx(rt, "GRANT", {"to": "0x" + "ab" * 20, "kind": "individual", "stage": 0}))
        rt.apply(make_tx(rt, "LOAN_OPEN", {"borrower": "0x" + "cd" * 20, "kind": "micro", "principal": 10**18}))
        # fee payer needs balance: grant already credited recipient; fee from king inventory
        rt.apply(make_tx(rt, "FEE", {"payer": rt.state["king"], "amount": 10**15, "operatingCost": 10**14}))
        state_path.write_bytes(rt.export_sealed(pw))
        print(rt.root())
        return 0
    if args.cmd == "export":
        rt = Runtime.restore_sealed(state_path.read_bytes(), pw)
        Path(args.out).write_bytes(rt.export_sealed(args.pw.encode()))
        print(rt.root())
        return 0
    if args.cmd == "restore":
        rt = Runtime.restore_sealed(Path(args.inp).read_bytes(), args.pw.encode())
        Path(args.out_root).write_text(rt.root())
        print(rt.root())
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
