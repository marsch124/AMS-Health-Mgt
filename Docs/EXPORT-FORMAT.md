# The encrypted export (`.amshx`)

One file with everything: `health.json`, the change log (`logg/*.jsonl`), the device series (`serier/*.json`), the sent log (`skickat/*.jsonl`) and the original papers (`original/<person>/<file>`).
Written by `Core/Sources/HealthCore/Export.swift`, opened by the app (Settings › Exportera › Öppna ett exportarkiv) or by
`Tools/open-export.py`. Chosen over Apple's `.aea` archive because CryptoKit + CommonCrypto work the same on iPhone, iPad and Mac
and the format can be tested in seconds; the format is small enough to open with any script.

## Outer layer (all numbers big endian)

| bytes | content |
|---|---|
| 8 | magic `AMSHEX1` + newline |
| 4 | PBKDF2 rounds (600 000 when written) |
| 16 | random salt |
| rest | AES-256-GCM, combined: nonce (12) · ciphertext · tag (16) |

* Key: PBKDF2-HMAC-SHA256 over the passphrase (UTF-8, Unicode normal form C), the salt, the rounds; 32 bytes.
* The first 28 bytes (magic, rounds, salt) are the GCM *associated data*, so changing any byte of the file — header included — makes opening fail.
  A wrong passphrase and a changed file give the same failure on purpose.
* Minimum passphrase length: 10 characters.

## Inner layer (the plaintext)

`u32 count`, then per file: `u32 name length`, name (UTF-8, `/` as separator), `u64 size`, the bytes.
Names must never contain `..` or start with `/` (the readers refuse such names).

## Open with a script

`python3 Tools/open-export.py <file.amshx> <output folder>` (needs the third-party package `cryptography`, not part of Python: `python3 -m pip install cryptography`; it asks for the passphrase).

## Limits in 0.1

The whole archive is sealed in one piece in memory (AES-GCM in CryptoKit has no streaming form). The files are packed entry by entry into one buffer, so memory use is about twice the total size (the packed plaintext plus the sealed copy). A very large papers folder (hundreds of megabytes) is better exported on the Mac; the export page says so.

## The care export (.json) is a different thing

"Exportera för vården" (Settings › Exportera, or Profil) writes a `.json` patient summary in HL7 FHIR R4 (International Patient Summary), made by `Core/Sources/HealthCore/Fhir.swift`.
It is for handing to health care, not a backup: it holds only some of the records, one person per file, and the app cannot read it back.
It is NOT encrypted — anyone who has the file can read all of it — and it leaves out the personnummer unless switched on for that file.
Nothing about it changes the `.amshx` archive above, which stays the only complete copy outside iCloud.
