# Foundation R4 — manual distribution staging and signature

R3 43207d1e88c8ea6f8aa3ad3e58b4ae00e71a52a5 license inventory PASS in push 48120812589 and PR 48120827786. Log confirms Rust 277/246, npm 4, Godot 2. R3 full native workflows still pending at review.

R4 introduces schema 2: exact six payloads per platform (launcher, game, PCK, THIRD-PARTY-NOTICES.zip, CORRESPONDING-SOURCES.zip, LEIA-ME.txt). Manifest + detached Ed25519 signature cover all six file sizes and SHA-256. Schema 1 retained only for old test proof; CLI defaults to schema 2. Trust key and fingerprint must come from outside the package. A schema 1 package must not pass a schema 2 verification. Neither launcher nor update/install mechanism changed.

## Owner workflow (not authorization to publish)

1. After final CI and homologation, select matching launcher and game artifacts from successful runs of the exact approved revision. Verify artifact run metadata independently; game DEV checksums alone do not bind Git revision. Do not mix head and PR merge artifacts. Extract to separate clean directories; do not use real installation as input.
2. Assemble a reviewed distribution input directory containing exactly THIRD-PARTY-NOTICES.zip, CORRESPONDING-SOURCES.zip, LEIA-ME.txt. Include actual applicable copyright/license notices, corresponding source where required, platform requirements, manual installation procedure, and known limitations. Audit evidence alone is not a distribution clearance. Review archive contents, native dependencies and embedded build helpers before staging. Script treats these as opaque, approved bytes, not as proof of license compliance.
3. From the repository root, stage using Python 3.11+:

    python3 OzTools/release-proof/prepare_foundation_distribution.py stage --platform linux-x86_64 --revision FULL_APPROVED_SHA --launcher /path/to/launcher-dev --game /path/to/game-dev --distribution /path/to/reviewed-docs --output /path/to/new-unsigned

4. Owner controls production Ed25519 key, preferably encrypted and offline. Never put private material in repository, chat, CI or release archive. If no key exists, owner may generate one locally using OpenSSL genpkey -algorithm ED25519 -aes-256-cbc -out private.pem with restrictive permissions, then derive public key with openssl pkey -in private.pem -pubout -out public.pem. Fingerprint is SHA-256 of DER SubjectPublicKeyInfo; obtain independently with openssl pkey -pubin -in public.pem -outform DER | sha256sum. Publish public trust key/fingerprint through a trusted independent channel; not just with untrusted package.
5. Only after explicit distribution review and local acceptance, sign locally:

    python3 OzTools/release-proof/prepare_foundation_distribution.py sign --platform linux-x86_64 --revision FULL_APPROVED_SHA --unsigned /path/to/new-unsigned --private-key /safe/private.pem --public-key /safe/public.pem --key-id TRUSTED_FINGERPRINT --sequence 1 --reviewed-and-approved --output /path/to/new-signed

6. Verify independently using verify_release_signature.py --schema 2 --directory /path/to/new-signed --public-key /safe/public.pem --key-id TRUSTED_FINGERPRINT --platform linux-x86_64 --version 0.1.0 --revision FULL_APPROVED_SHA --min-sequence 1. Repeat for windows-x86_64. Archive the verified directory preserving executable bits; extract into a clean folder and verify again. A failed staging/signing attempt may leave an incomplete new directory; never publish it. No overwrite of previous output. Keep input/output private and immutable during operation; no hostile filesystem or concurrent-writer guarantees.

No production key, real signature, official tag, release or merge created here. OpenSSL signature is a detached package-integrity contract, not Authenticode or platform notarization and not integrated with OzLauncher. Final content review, owner-controlled signing, real Linux/Windows acceptance and explicit merge remain gates. World paused. CI uses disposable keys and synthetic payloads only.
