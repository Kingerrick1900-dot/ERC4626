#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KINGDOM_OFFLINE=1
export KINGDOM_HOME
KINGDOM_HOME="$(mktemp -d)"
export KINGDOM_SEAL="accept-seal"
python3 -m kingdom boot
ROOT1="$(python3 - <<'PY'
from kingdom.runtime import Runtime
import os
from pathlib import Path
rt = Runtime.restore_sealed(Path(os.environ["KINGDOM_HOME"], "state.bin").read_bytes(), os.environ["KINGDOM_SEAL"].encode())
print(rt.root())
print(rt.export_plain().hex())
PY
)"
# restore on a "second machine" directory
HOME2="$(mktemp -d)"
python3 -m kingdom restore --in "$KINGDOM_HOME/state.bin" --pass "$KINGDOM_SEAL" --out-root "$HOME2/root.txt"
ROOT2="$(cat "$HOME2/root.txt")"
test "$ROOT1" != ""
python3 - <<PY
from kingdom.runtime import Runtime
from pathlib import Path
import os
a = Runtime.restore_sealed(Path("$KINGDOM_HOME/state.bin").read_bytes(), b"accept-seal")
b = Runtime.restore_sealed(Path("$KINGDOM_HOME/state.bin").read_bytes(), b"accept-seal")
assert a.export_plain() == b.export_plain()
assert a.root() == Path("$HOME2/root.txt").read_text().strip()
print("ACCEPT offline restore", a.root())
PY
