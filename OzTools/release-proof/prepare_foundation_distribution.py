"""Stage and sign a reviewed Foundation distribution offline; never upload it."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

import verify_release_signature as v

# Reuse the strict historical DEV launcher manifest contract.
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "OzLauncher" / "scripts"))
import dev_manifest

def folder(path):
    path = Path(path)
    if path.is_symlink() or not path.is_dir():
        raise ValueError("Expected a real directory")
    return path.resolve()

def identity(platform, version, revision, sequence):
    if platform not in v.PLATFORMS_V2 or not re.fullmatch(r"0\.1\.(0|[1-9][0-9]*)", version):
        raise ValueError("Expected Foundation 0.1.x and supported platform")
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Expected exact Git revision")
    if type(sequence) is not int or not 1 <= sequence <= 2**63-1:
        raise ValueError("Invalid sequence")

def copy_exact(source, dest):
    before = v.hash_file(source)
    shutil.copy2(source, dest)
    if v.hash_file(dest) != before:
        raise ValueError("Staged copy mismatch")

def stage(launcher, game, distribution, output, platform, revision, version="0.1.0"):
    identity(platform, version, revision, 1)
    launcher, game, distribution = map(folder, (launcher, game, distribution))
    output = Path(output)
    for root in (launcher, game, distribution):
        if output.resolve().is_relative_to(root):
            raise ValueError("Output must be separate from input")
    launcher_exe = "OzLauncher.exe" if platform.startswith("windows") else "OzLauncher"
    game_exe = "OzGame.exe" if platform.startswith("windows") else "OzGame"
    dev_manifest.verify(launcher, platform, revision)
    game_files = {game_exe, "OzGame.pck"}
    if {p.name for p in game.iterdir()} != game_files | {"SHA256SUMS.txt", "LEIA-ME.txt"}:
        raise ValueError("Unexpected game DEV inventory")
    sums = v.read_regular(game / "SHA256SUMS.txt", 65536).decode("utf-8")
    expected = "".join(f"{v.hash_file(game / name)[1]}  {name}\n" for name in (game_exe, "OzGame.pck"))
    if sums != expected:
        raise ValueError("Game DEV checksum mismatch")
    if {p.name for p in distribution.iterdir()} != v.DISTRIBUTION_FILES:
        raise ValueError("Distribution review inputs incomplete or unexpected")
    for name in v.DISTRIBUTION_FILES:
        v.hash_file(distribution / name)
    output.mkdir(parents=False, exist_ok=False)
    copy_exact(launcher / launcher_exe, output / launcher_exe)
    for name in game_files:
        copy_exact(game / name, output / name)
    for name in v.DISTRIBUTION_FILES:
        copy_exact(distribution / name, output / name)
    if platform.startswith("linux"):
        for name in (launcher_exe, game_exe):
            (output / name).chmod(0o755)
    if {p.name for p in output.iterdir()} != v.PLATFORMS_V2[platform]:
        raise ValueError("Staging inventory mismatch")
    print("OZ_UNSIGNED_DISTRIBUTION_STAGED", revision, platform)

def sign(unsigned, output, private_key, public_key, expected_key_id, platform, version, revision, sequence):
    identity(platform, version, revision, sequence)
    unsigned = folder(unsigned)
    output, private_key, public_key = map(Path, (output, private_key, public_key))
    if output.resolve().is_relative_to(unsigned):
        raise ValueError("Output must be separate from staged input")
    for key in (private_key, public_key):
        if key.resolve().is_relative_to(unsigned) or key.resolve().is_relative_to(output.resolve()):
            raise ValueError("Keys must be outside distribution")
        if key.is_symlink() or not key.is_file():
            raise ValueError("Expected regular external key")
    kid = v.key_id(v.read_regular(public_key, 8192))
    if kid != expected_key_id:
        raise ValueError("Unexpected independently supplied key fingerprint")
    expected = v.PLATFORMS_V2[platform]
    if {p.name for p in unsigned.iterdir()} != expected:
        raise ValueError("Unexpected unsigned inventory")
    output.mkdir(parents=False, exist_ok=False)
    # A failure leaves an incomplete NEW output for inspection, never overwrites
    # a prior signed package. Do not publish unless final verification passes.
    files = []
    for name in sorted(expected):
        copy_exact(unsigned / name, output / name)
        size, digest = v.hash_file(output / name)
        files.append({"name": name, "size": size, "sha256": digest})
    manifest = {"schema": 2, "kind": "oz-foundation-release", "key_id": kid,
                "platform": platform, "version": version, "revision": revision,
                "sequence": sequence, "files": files}
    (output / v.MANIFEST).write_bytes((json.dumps(manifest, indent=2, sort_keys=True) + "\n").encode("utf-8"))
    # No passphrase on the command line, no CI secrets, no private key copy.
    subprocess.run(["openssl", "pkeyutl", "-sign", "-rawin", "-inkey", str(private_key),
                    "-in", str(output / v.MANIFEST), "-out", str(output / v.SIGNATURE)],
                   check=True, timeout=120)
    v.verify(output, public_key, kid, platform, version, revision, sequence, schema=2)
    print("OZ_SIGNED_DISTRIBUTION_VERIFIED", revision, platform)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="mode", required=True)
    stage_parser = sub.add_parser("stage")
    sign_parser = sub.add_parser("sign")
    for parser in (stage_parser, sign_parser):
        parser.add_argument("--platform", choices=sorted(v.PLATFORMS_V2), required=True)
        parser.add_argument("--revision", required=True)
        parser.add_argument("--version", default="0.1.0")
        parser.add_argument("--output", type=Path, required=True)
    for name in ("launcher", "game", "distribution"):
        stage_parser.add_argument("--" + name, type=Path, required=True)
    for name in ("unsigned", "private-key", "public-key"):
        sign_parser.add_argument("--" + name, type=Path, required=True)
    sign_parser.add_argument("--key-id", required=True)
    sign_parser.add_argument("--sequence", type=int, required=True)
    sign_parser.add_argument("--reviewed-and-approved", action="store_true", required=True,
                             help="Owner confirms artifact provenance, local acceptance and distribution obligations")
    a = p.parse_args()
    if a.mode == "stage":
        stage(a.launcher, a.game, a.distribution, a.output, a.platform, a.revision, a.version)
    else:
        sign(a.unsigned, a.output, a.private_key, a.public_key, a.key_id, a.platform, a.version, a.revision, a.sequence)

if __name__ == "__main__":
    main()
