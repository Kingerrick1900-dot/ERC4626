import json
from hashlib import sha256


def canonical(obj) -> bytes:
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=True).encode()


def digest(obj) -> str:
    return sha256(canonical(obj)).hexdigest()


def sha256_hex(data: bytes) -> str:
    return sha256(data).hexdigest()
