#!/usr/bin/env python3
"""Opens an AMS Health Mgt export (.amshx) into a folder. Format: Docs/EXPORT-FORMAT.md.

REQUIRES the third-party package "cryptography" (it is NOT part of Python's standard library):
        python3 -m pip install cryptography
Use:    python3 Tools/open-export.py "AMS Health Mgt export 2026-11-30.amshx" ./utpackat
"""
import getpass, hashlib, os, struct, sys, unicodedata
try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
except ImportError:
    sys.exit("Paketet \"cryptography\" saknas. Installera det först:  python3 -m pip install cryptography")

MAGIC = b"AMSHEX1\n"

def open_export(blob: bytes, passphrase: str) -> bytes:
    head = len(MAGIC) + 4 + 16
    if len(blob) < head + 28 or blob[:len(MAGIC)] != MAGIC:
        sys.exit("Det här är ingen exportfil från appen.")
    rounds = struct.unpack(">I", blob[8:12])[0]
    salt = blob[12:28]
    key = hashlib.pbkdf2_hmac("sha256", unicodedata.normalize("NFC", passphrase).encode(), salt, rounds, 32)
    try:
        return AESGCM(key).decrypt(blob[head:head + 12], blob[head + 12:], blob[:head])
    except Exception:
        sys.exit("Fel lösenfras, eller så har filen ändrats.")

def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    plain = open_export(open(sys.argv[1], "rb").read(), getpass.getpass("Lösenfras: "))
    out, at = sys.argv[2], 0
    (count,) = struct.unpack_from(">I", plain, at); at += 4
    for _ in range(count):
        (n,) = struct.unpack_from(">I", plain, at); at += 4
        name = plain[at:at + n].decode(); at += n
        (size,) = struct.unpack_from(">Q", plain, at); at += 8
        data = plain[at:at + size]; at += size
        parts = [p for p in name.split("/") if p]
        if not parts or ".." in parts or name.startswith("/"):
            print("hoppar över ett ogiltigt namn:", name); continue
        target = os.path.join(out, *parts)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        open(target, "wb").write(data)
    print("Klart:", count, "filer i", out)

if __name__ == "__main__":
    main()
