"""Minimal secp256k1 for Pedersen commitments and ZK receipts. Pure Python."""

P = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F
N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
GX = 0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798
GY = 0x483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8
G = (GX, GY)


def _inv(a, m=P):
    return pow(a % m, -1, m)


def add(p, q):
    if p is None:
        return q
    if q is None:
        return p
    x1, y1 = p
    x2, y2 = q
    if x1 == x2 and (y1 + y2) % P == 0:
        return None
    if p == q:
        lam = (3 * x1 * x1) * _inv(2 * y1) % P
    else:
        lam = (y2 - y1) * _inv(x2 - x1) % P
    x3 = (lam * lam - x1 - x2) % P
    y3 = (lam * (x1 - x3) - y1) % P
    return (x3, y3)


def mul(k, p=G):
    k %= N
    r = None
    a = p
    while k:
        if k & 1:
            r = add(r, a)
        a = add(a, a)
        k >>= 1
    return r


def ser(p):
    if p is None:
        return b"\x00" * 33
    x, y = p
    return bytes([2 + (y & 1)]) + x.to_bytes(32, "big")


def hash_to_scalar(*parts: bytes) -> int:
    from hashlib import sha256

    h = sha256()
    for p in parts:
        h.update(p)
    return int.from_bytes(h.digest(), "big") % N


def hash_to_point(label: bytes):
    from hashlib import sha256

    for i in range(256):
        x = int.from_bytes(sha256(label + bytes([i])).digest(), "big") % P
        y2 = (pow(x, 3, P) + 7) % P
        y = pow(y2, (P + 1) // 4, P)
        if pow(y, 2, P) == y2:
            if y & 1:
                y = P - y
            return (x, y)
    raise RuntimeError("hash_to_point")


H = hash_to_point(b"kingdom-pedersen-H")
