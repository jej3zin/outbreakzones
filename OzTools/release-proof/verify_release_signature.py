"""Offline Ed25519 release verification. Not integrated into OzLauncher."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import stat
import subprocess
import tempfile

MANIFEST = "release-manifest.json"
SIGNATURE = "release-manifest.ed25519"
MAX_MANIFEST = 65536
MAX_FILE = 4 * 1024**3
PLATFORMS = {
    "linux-x86_64": {"OzLauncher", "OzGame", "OzGame.pck"},
    "windows-x86_64": {"OzLauncher.exe", "OzGame.exe", "OzGame.pck"},
}
# Schema 2 authenticates the distribution documents and corresponding source
# archives too. Schema 1 remains available for the historical proof only.
DISTRIBUTION_FILES = {"THIRD-PARTY-NOTICES.zip", "CORRESPONDING-SOURCES.zip", "LEIA-ME.txt"}
PLATFORMS_V2 = {platform: names | DISTRIBUTION_FILES for platform, names in PLATFORMS.items()}
# DER SubjectPublicKeyInfo for an Ed25519 public key (OID 1.3.101.112).
SPKI_PREFIX = bytes.fromhex("302a300506032b6570032100")

def fail(message):
    raise ValueError(message)

def read_regular(path, maximum):
    mode = path.lstat().st_mode
    if not stat.S_ISREG(mode) or path.is_symlink():
        fail(f"Not a regular file: {path.name}")
    if not 0 < path.stat().st_size <= maximum:
        fail(f"Invalid size: {path.name}")
    with path.open("rb") as stream:
        data = stream.read(maximum + 1)
    if not 0 < len(data) <= maximum:
        fail(f"Invalid read size: {path.name}")
    return data

def openssl(*args):
    result = subprocess.run(["openssl", *map(str, args)], capture_output=True, timeout=10)
    if result.returncode:
        fail("OpenSSL verification or key parsing failed")
    return result.stdout

def key_id(public_pem):
    with tempfile.TemporaryDirectory(prefix="oz-key-") as directory:
        path = Path(directory) / "key.pem"
        path.write_bytes(public_pem)
        der = openssl("pkey", "-pubin", "-in", path, "-outform", "DER")
    if len(der) != len(SPKI_PREFIX) + 32 or not der.startswith(SPKI_PREFIX):
        fail("Expected Ed25519 public key")
    return hashlib.sha256(der).hexdigest()

def verify_signature(public_pem, manifest, signature):
    if len(signature) != 64:
        fail("Invalid Ed25519 signature length")
    with tempfile.TemporaryDirectory(prefix="oz-sig-") as directory:
        root = Path(directory)
        key, message, sig = root/"key.pem", root/"manifest", root/"signature"
        key.write_bytes(public_pem)
        message.write_bytes(manifest)
        sig.write_bytes(signature)
        openssl("pkeyutl", "-verify", "-rawin", "-pubin", "-inkey", key,
                "-in", message, "-sigfile", sig)

def strict_object(pairs):
    result = {}
    for name, value in pairs:
        if name in result:
            fail("Duplicate JSON key")
        result[name] = value
    return result

def hash_file(path):
    mode = path.lstat().st_mode
    if not stat.S_ISREG(mode) or path.is_symlink():
        fail(f"Invalid payload: {path.name}")
    if not 0 < path.stat().st_size <= MAX_FILE:
        fail(f"Invalid payload size: {path.name}")
    digest, count = hashlib.sha256(), 0
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024*1024), b""):
            count += len(chunk)
            if count > MAX_FILE:
                fail("Payload exceeds size limit")
            digest.update(chunk)
    return count, digest.hexdigest()

def verify(directory, public_key, expected_key_id, platform, version, revision, min_sequence, schema=1):
    directory = Path(directory)
    public_key = Path(public_key)
    if directory.is_symlink() or not directory.is_dir():
        fail("Invalid package directory")
    if public_key.resolve().is_relative_to(directory.resolve()):
        fail("Trust key must be provisioned outside package")
    if type(schema) is not int or schema not in (1, 2):
        fail("Invalid independently supplied schema")
    if platform not in PLATFORMS or not re.fullmatch(r"[0-9a-f]{40}", revision):
        fail("Invalid expected platform/revision")
    if not re.fullmatch(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", version):
        fail("Invalid expected release version")
    if type(min_sequence) is not int or not 1 <= min_sequence <= 2**63-1:
        fail("Invalid independently supplied sequence floor")
    key = read_regular(public_key, 8192)
    kid = key_id(key)
    if kid != expected_key_id:
        fail("Untrusted public key fingerprint")
    raw = read_regular(directory / MANIFEST, MAX_MANIFEST)
    signature = read_regular(directory / SIGNATURE, 64)
    # Authenticate exact bytes BEFORE parsing or trusting manifest-controlled fields.
    verify_signature(key, raw, signature)
    manifest = json.loads(raw.decode("utf-8"), object_pairs_hook=strict_object,
                          parse_constant=lambda value: fail("Nonfinite JSON constant"))
    expected_fields = {"schema", "kind", "key_id", "platform", "version", "revision", "sequence", "files"}
    if not isinstance(manifest, dict) or set(manifest) != expected_fields:
        fail("Unknown manifest fields")
    if type(manifest["schema"]) is not int or manifest["schema"] != schema or manifest["kind"] != "oz-foundation-release":
        fail("Unsupported manifest format")
    if (manifest["key_id"], manifest["platform"], manifest["version"], manifest["revision"]) != (kid, platform, version, revision):
        fail("Release identity mismatch")
    seq = manifest["sequence"]
    if type(seq) is not int or not min_sequence <= seq <= 2**63-1:
        fail("Release rollback or invalid sequence")
    expected = (PLATFORMS_V2 if schema == 2 else PLATFORMS)[platform]
    if {p.name for p in directory.iterdir()} != expected | {MANIFEST, SIGNATURE}:
        fail("Package inventory mismatch")
    files = manifest["files"]
    if not isinstance(files, list) or len(files) != len(expected):
        fail("Manifest inventory mismatch")
    seen = set()
    for item in files:
        if not isinstance(item, dict) or set(item) != {"name", "size", "sha256"}:
            fail("Invalid payload record")
        name = item["name"]
        if not isinstance(name, str) or name not in expected or name in seen:
            fail("Unexpected or duplicate payload path")
        seen.add(name)
        if type(item["size"]) is not int or not 0 < item["size"] <= MAX_FILE:
            fail("Invalid declared size")
        if not isinstance(item["sha256"], str) or not re.fullmatch(r"[0-9a-f]{64}", item["sha256"]):
            fail("Invalid declared digest")
        size, sha = hash_file(directory / name)
        if (size, sha) != (item["size"], item["sha256"]):
            fail(f"Payload digest/size mismatch: {name}")
    return manifest

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--directory", type=Path, required=True)
    p.add_argument("--public-key", type=Path, required=True)
    p.add_argument("--key-id", required=True)
    p.add_argument("--platform", choices=sorted(PLATFORMS), required=True)
    p.add_argument("--version", required=True)
    p.add_argument("--revision", required=True)
    p.add_argument("--min-sequence", type=int, required=True)
    p.add_argument("--schema", type=int, choices=(1, 2), default=2, help="Use 1 only for historical test packages")
    a = p.parse_args()
    verify(a.directory, a.public_key, a.key_id, a.platform, a.version, a.revision, a.min_sequence, schema=a.schema)
    print("OZ_SIGNATURE_CONTRACT_PASS")

if __name__ == "__main__":
    main()
