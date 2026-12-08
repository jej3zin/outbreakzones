"""Strict developer-package manifest. Checks integrity, never authenticity."""
import hashlib
import json
from pathlib import Path
import re
import stat

MANIFEST = "DEV-MANIFEST.json"
COMMON = {"Cargo.lock", "package-lock.json", "LEIA-ME.txt"}
EXPECTED = {"linux-x86_64": COMMON | {"OzLauncher"}, "windows-x86_64": COMMON | {"OzLauncher.exe"}}

def digest(path: Path) -> str:
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()

def regular(path: Path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_size <= 0:
        raise ValueError(f"Not a nonempty regular file: {path.name}")
    return info

def make_manifest(directory: Path, platform: str, revision: str) -> None:
    expected = EXPECTED[platform]
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Expected full Git revision")
    if {p.name for p in directory.iterdir()} != expected:
        raise ValueError("Unexpected package contents")
    files = [{"name": name, "size": regular(directory / name).st_size, "sha256": digest(directory / name)}
             for name in sorted(expected)]
    data = {"schema": 1, "kind": "ozlauncher-dev", "platform": platform, "revision": revision, "files": files}
    (directory / MANIFEST).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    (directory / "SHA256SUMS.txt").write_text(
        "".join(f"{p['sha256']}  {p['name']}\n" for p in files)
        + f"{digest(directory / MANIFEST)}  {MANIFEST}\n", encoding="utf-8", newline="\n")

def verify(directory: Path, platform: str, revision: str) -> None:
    expected = EXPECTED[platform]
    if {p.name for p in directory.iterdir()} != expected | {MANIFEST, "SHA256SUMS.txt"}:
        raise ValueError("Missing or unexpected package files")
    path = directory / MANIFEST
    if regular(path).st_size > 65536:
        raise ValueError("Oversized manifest")
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or set(data) != {"schema", "kind", "platform", "revision", "files"}:
        raise ValueError("Unexpected manifest schema")
    if type(data["schema"]) is not int or data["schema"] != 1 or data["kind"] != "ozlauncher-dev":
        raise ValueError("Unexpected package kind")
    if not re.fullmatch(r"[0-9a-f]{40}", revision) or data["platform"] != platform or data["revision"] != revision:
        raise ValueError("Platform or revision mismatch")
    entries = data["files"]
    if not isinstance(entries, list) or len(entries) != len(expected):
        raise ValueError("Unexpected file inventory")
    seen = set()
    for item in entries:
        if not isinstance(item, dict) or set(item) != {"name", "size", "sha256"}:
            raise ValueError("Invalid file record")
        name = item["name"]
        if not isinstance(name, str) or name not in expected or name in seen:
            raise ValueError("Invalid or duplicate file name")
        seen.add(name)
        target = directory / name
        if type(item["size"]) is not int or item["size"] != regular(target).st_size:
            raise ValueError(f"Size mismatch: {name}")
        if not isinstance(item["sha256"], str) or not re.fullmatch(r"[0-9a-f]{64}", item["sha256"]) or digest(target) != item["sha256"]:
            raise ValueError(f"Digest mismatch: {name}")
    sums = directory / "SHA256SUMS.txt"
    if regular(sums).st_size > 65536:
        raise ValueError("Oversized checksum list")
    exact = "".join(f"{p['sha256']}  {p['name']}\n" for p in sorted(entries, key=lambda p: p["name"]))
    exact += f"{digest(path)}  {MANIFEST}\n"
    if sums.read_text(encoding="utf-8") != exact:
        raise ValueError("Checksum list mismatch")
