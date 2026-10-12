#!/usr/bin/env python3
"""Decrypt the MHXX Dex database (System.Data.SQLite legacy RC4 codec).

The Windows app stores its SQLite DB disguised as `System.Data.SQLite.Linq.dll`.
System.Data.SQLite's legacy codec encrypts each page independently with RC4,
keyed by the first 16 bytes of SHA-1(UTF-8 password).

The connection string in the exe ends with a decoy password ("DontStealMyWork!").
At runtime the app strips it and appends a password assembled from three int[]
field-RVA arrays (D_0085c000/28/48) in the static constructor of class 'ᜈ'.

Usage (from the dex folder, `MHXX Dex/`):
    python3 -I Tools/decrypt_db.py "Windows/System.Data.SQLite.Linq.dll" /tmp/raw.sqlite
    sqlite3 /tmp/raw.sqlite "VACUUM INTO 'Xcode/MHXX Dex/Resources/mhxx.sqlite'"
"""
import hashlib
import sys

PASSWORD = "Thank_You_Ryozo_Tsujimoto!"


def rc4_keystream_xor(key: bytes, data: bytes) -> bytes:
    s = list(range(256))
    j = 0
    for i in range(256):
        j = (j + s[i] + key[i % len(key)]) & 0xFF
        s[i], s[j] = s[j], s[i]
    out = bytearray(len(data))
    i = j = 0
    for n, b in enumerate(data):
        i = (i + 1) & 0xFF
        j = (j + s[i]) & 0xFF
        s[i], s[j] = s[j], s[i]
        out[n] = b ^ s[(s[i] + s[j]) & 0xFF]
    return bytes(out)


def main(src: str, dst: str) -> None:
    key = hashlib.sha1(PASSWORD.encode("utf-8")).digest()[:16]
    data = open(src, "rb").read()

    header = rc4_keystream_xor(key, data[:100])
    if not header.startswith(b"SQLite format 3\x00"):
        sys.exit("error: wrong key or not an encrypted SQLite file")
    page_size = int.from_bytes(header[16:18], "big")
    if page_size == 1:
        page_size = 65536
    if len(data) % page_size:
        sys.exit(f"error: file size {len(data)} is not a multiple of page size {page_size}")

    with open(dst, "wb") as out:
        for offset in range(0, len(data), page_size):
            out.write(rc4_keystream_xor(key, data[offset:offset + page_size]))
    print(f"decrypted {len(data) // page_size} pages of {page_size} bytes -> {dst}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
