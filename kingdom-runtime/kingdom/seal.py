import os
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
from cryptography.hazmat.primitives import hashes


def _key(passphrase: bytes, salt: bytes) -> bytes:
    kdf = PBKDF2HMAC(algorithm=hashes.SHA256(), length=32, salt=salt, iterations=200_000)
    return kdf.derive(passphrase)


def encrypt(plaintext: bytes, passphrase: bytes) -> bytes:
    salt = os.urandom(16)
    nonce = os.urandom(12)
    ct = AESGCM(_key(passphrase, salt)).encrypt(nonce, plaintext, b"kingdom-v1")
    return b"KNG1" + salt + nonce + ct


def decrypt(blob: bytes, passphrase: bytes) -> bytes:
    if blob[:4] != b"KNG1":
        raise ValueError("bad seal")
    salt, nonce, ct = blob[4:20], blob[20:32], blob[32:]
    return AESGCM(_key(passphrase, salt)).decrypt(nonce, ct, b"kingdom-v1")
