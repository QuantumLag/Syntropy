"""Password hashing and generation, shared by staff and volunteer accounts."""

import hashlib
import hmac
import secrets

from fastapi import HTTPException

_ALPHABET = "abcdefghjkmnpqrstuvwxyz23456789"  # no 0/o, 1/l/i: passwords get read out loud
MIN_LENGTH = 8
_COMMON = {"password", "12345678", "123456789", "1234567890", "qwertyui", "syntropy", "syntropy2024",
           "field2024", "password1", "password123", "11111111", "iloveyou", "bangalore", "bengaluru"}


def new_password(length: int = 8) -> str:
    return "".join(secrets.choice(_ALPHABET) for _ in range(length))


def _scrypt(password: str, salt: bytes) -> bytes:
    return hashlib.scrypt(password.encode(), salt=salt, n=2**14, r=8, p=1)


def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    return f"scrypt${salt.hex()}${_scrypt(password, salt).hex()}"


def check_password(password: str, stored: str) -> bool:
    try:
        _, salt, digest = stored.split("$")
        return hmac.compare_digest(_scrypt(password, bytes.fromhex(salt)), bytes.fromhex(digest))
    except ValueError:
        return False


def check_strength(password: str, username: str = "") -> None:
    if len(password) < MIN_LENGTH:
        raise HTTPException(status_code=400, detail=f"Use at least {MIN_LENGTH} characters.")
    if len(password) > 200:
        raise HTTPException(status_code=400, detail="That password is too long.")
    if password.lower() in _COMMON or password.lower() == username.lower():
        raise HTTPException(status_code=400, detail="That password is too easy to guess. Choose another.")
