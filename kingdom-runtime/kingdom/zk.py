"""ZK solvency receipts. Public: commitment, threshold, ok. Private: balance."""

from .secp import G, H, N, P, add, hash_to_scalar, mul, ser

BITS = 64


def commit(value: int, blind: int):
    return add(mul(value % N, G), mul(blind % N, H))


def _pt(hx: str):
    b = bytes.fromhex(hx)
    x = int.from_bytes(b[1:], "big")
    y2 = (pow(x, 3, P) + 7) % P
    y = pow(y2, (P + 1) // 4, P)
    if pow(y, 2, P) != y2:
        raise ValueError("point")
    if (y & 1) != (b[0] & 1):
        y = P - y
    return (x, y)


def _neg(p):
    return (p[0], P - p[1])


def prove_bit(bit: int, blind: int, salt: bytes, idx: int) -> dict:
    """OR proof: commitment opens to 0 or 1."""
    if bit not in (0, 1):
        raise ValueError("bit")
    C = commit(bit, blind)
    # Real branch
    k = hash_to_scalar(salt, b"k", idx.to_bytes(2, "big"), bytes([bit]))
    # Fake branch
    e_fake = hash_to_scalar(salt, b"ef", idx.to_bytes(2, "big"), bytes([bit]))
    s_fake = hash_to_scalar(salt, b"sf", idx.to_bytes(2, "big"), bytes([bit]))

    if bit == 0:
        R0 = mul(k, H)
        # fake for bit 1: C - G
        C1 = add(C, _neg(G))
        R1 = add(mul(s_fake, H), _neg(mul(e_fake, C1)))
    else:
        C1 = add(C, _neg(G))
        R1 = mul(k, H)
        R0 = add(mul(s_fake, H), _neg(mul(e_fake, C)))

    e = hash_to_scalar(salt, ser(C), ser(R0), ser(R1), idx.to_bytes(2, "big"))
    if bit == 0:
        e0 = (e - e_fake) % N
        s0 = (k + e0 * blind) % N
        e1, s1 = e_fake, s_fake
    else:
        e1 = (e - e_fake) % N
        s1 = (k + e1 * blind) % N
        e0, s0 = e_fake, s_fake
    return {
        "C": ser(C).hex(),
        "R0": ser(R0).hex(),
        "R1": ser(R1).hex(),
        "e0": e0,
        "e1": e1,
        "s0": s0,
        "s1": s1,
    }


def verify_bit(pr: dict, salt: bytes, idx: int) -> bool:
    C = _pt(pr["C"])
    R0 = _pt(pr["R0"])
    R1 = _pt(pr["R1"])
    e = hash_to_scalar(salt, ser(C), ser(R0), ser(R1), idx.to_bytes(2, "big"))
    if (pr["e0"] + pr["e1"]) % N != e:
        return False
    if mul(pr["s0"], H) != add(R0, mul(pr["e0"], C)):
        return False
    C1 = add(C, _neg(G))
    if mul(pr["s1"], H) != add(R1, mul(pr["e1"], C1)):
        return False
    return True


def prove_public(balance: int, threshold: int, salt: bytes) -> dict:
    if not (0 <= balance < (1 << BITS) and 0 <= threshold < (1 << BITS)):
        raise ValueError("range")
    ok = balance >= threshold
    # ok path: delta = balance - threshold; fail path: delta = threshold - 1 - balance
    delta = (balance - threshold) if ok else (threshold - 1 - balance)
    if delta < 0:
        raise ValueError("delta")
    salt_b = salt + (b"\x01" if ok else b"\x00")
    bits = []
    acc = 0
    C_sum = None
    for i in range(BITS):
        bit = (delta >> i) & 1
        bi = hash_to_scalar(salt_b, b"blind", i.to_bytes(2, "big"))
        bits.append(prove_bit(bit, bi, salt_b, i))
        acc = (acc + (bi << i)) % N
        term = commit(bit, bi)
        for _ in range(i):
            term = add(term, term)
        C_sum = add(C_sum, term)
    # ok: same blinding so C_bal = C_delta + T*G
    # fail: opposite blinding so C_bal + C_delta = (T-1)*G
    bal_blind = acc if ok else ((-acc) % N)
    C_bal = commit(balance, bal_blind)
    return {
        "ok": ok,
        "threshold": threshold,
        "C_bal": ser(C_bal).hex(),
        "C_delta": ser(C_sum).hex(),
        "bits": bits,
    }


def verify_public(pub: dict, salt: bytes) -> bool:
    if len(pub.get("bits", [])) != BITS:
        return False
    if not (0 <= int(pub["threshold"]) < (1 << BITS)):
        return False
    ok = bool(pub["ok"])
    salt_b = salt + (b"\x01" if ok else b"\x00")
    C_sum = None
    for i, bp in enumerate(pub["bits"]):
        if not verify_bit(bp, salt_b, i):
            return False
        term = _pt(bp["C"])
        for _ in range(i):
            term = add(term, term)
        C_sum = add(C_sum, term)
    if ser(C_sum).hex() != pub["C_delta"]:
        return False
    C_bal = _pt(pub["C_bal"])
    C_delta = _pt(pub["C_delta"])
    T = int(pub["threshold"])
    if ok:
        return ser(add(C_delta, mul(T, G))).hex() == pub["C_bal"]
    if T == 0:
        return False
    # C_bal + C_delta == (T-1)*G  with shared blinding
    return ser(add(C_bal, C_delta)).hex() == ser(mul(T - 1, G)).hex()
