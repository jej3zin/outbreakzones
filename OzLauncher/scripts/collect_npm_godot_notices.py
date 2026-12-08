"""Collect exact npm production archives and Godot upstream notices for review."""
import argparse
import base64
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import tarfile
from urllib.parse import urlsplit
from urllib.request import urlopen

MAX_ARCHIVE = 32 * 1024 * 1024
MAX_MEMBER = 1024 * 1024
MAX_EXPANDED = 128 * 1024 * 1024
MAX_MEMBERS = 20000
GODOT_COMMIT = "ed1daf0bf001b61586d9930840f2f1394092c079"
GODOT_FILES = {"LICENSE.txt": "0e3ba08d6b2e8cf435241829c96f10b74e4356fe",
               "COPYRIGHT.txt": "758917ae4c861384e9596e2271534a4534859d87"}
PREFIXES = ("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT")

def fetch(url, maximum):
    with urlopen(url, timeout=30) as response:
        if urlsplit(response.geturl()).netloc != urlsplit(url).netloc or urlsplit(response.geturl()).scheme != "https":
            raise ValueError("Unexpected download redirect")
        data = response.read(maximum + 1)
    if not 0 < len(data) <= maximum:
        raise ValueError("Invalid download size")
    return data

def archive_notices(data, name, entry):
    expected = entry["integrity"]
    actual = "sha512-" + base64.b64encode(hashlib.sha512(data).digest()).decode("ascii")
    if expected != actual:
        raise ValueError("npm archive integrity mismatch")
    manifest, notices, seen = None, {}, set()
    total = 0
    with tarfile.open(fileobj=io.BytesIO(data), mode="r|gz") as archive:
        for index, member in enumerate(archive):
            if index >= MAX_MEMBERS:
                raise ValueError("Too many archive members")
            p = PurePosixPath(member.name)
            if p.is_absolute() or ".." in p.parts or not p.parts or p.parts[0] != "package":
                raise ValueError("Unexpected archive path")
            if member.name in seen:
                raise ValueError("Duplicate archive member")
            seen.add(member.name)
            total += member.size
            if total > MAX_EXPANDED:
                raise ValueError("Expanded archive exceeds limit")
            if member.isdir():
                continue
            if not member.isfile():
                raise ValueError("Unexpected archive member type")
            if member.name == "package/package.json" or p.name.upper().startswith(PREFIXES):
                if not 0 < member.size <= MAX_MEMBER:
                    raise ValueError("Invalid notice or manifest size")
                with archive.extractfile(member) as stream:
                    content = stream.read(MAX_MEMBER + 1)
                if len(content) != member.size:
                    raise ValueError("Truncated archive member")
                if member.name == "package/package.json":
                    manifest = json.loads(content)
                else:
                    notices[member.name] = content
    if not manifest or (manifest.get("name"), manifest.get("version"), manifest.get("license")) != (name, entry["version"], entry["license"]):
        raise ValueError("npm manifest identity mismatch")
    if not notices:
        raise ValueError("No npm notice candidates")
    return notices

def build(lock_path, output, download=fetch):
    output.mkdir(parents=True, exist_ok=False)
    records = []
    lock = json.loads(lock_path.read_text(encoding="utf-8"))
    if lock.get("lockfileVersion") != 3:
        raise ValueError("Unsupported npm lockfile")
    for path, entry in sorted(lock["packages"].items()):
        if not path or entry.get("dev"):
            continue
        name = path.rsplit("node_modules/", 1)[-1]
        url = entry["resolved"]
        u = urlsplit(url)
        if u.scheme != "https" or u.netloc != "registry.npmjs.org" or u.query or u.fragment or not u.path.endswith(".tgz"):
            raise ValueError("Unexpected npm registry URL")
        data = download(url, MAX_ARCHIVE)
        notices = archive_notices(data, name, entry)
        record = {"name": name, "version": entry["version"], "license": entry["license"],
                  "archive": url, "integrity": entry["integrity"], "notices": []}
        for number, (source, content) in enumerate(sorted(notices.items())):
            filename = f"npm-{len(records):03d}-{number:03d}.txt"
            (output / filename).write_bytes(content)
            record["notices"].append({"source": source, "file": filename, "sha256": hashlib.sha256(content).hexdigest()})
        records.append(record)
    if not records:
        raise ValueError("Empty production dependency inventory")
    godot = []
    for filename, digest in GODOT_FILES.items():
        url = f"https://raw.githubusercontent.com/godotengine/godot/{GODOT_COMMIT}/{filename}"
        content = download(url, MAX_MEMBER)
        if hashlib.sha1(b"blob " + str(len(content)).encode() + b"\0" + content).hexdigest() != digest:
            raise ValueError("Godot pinned notice blob mismatch")
        (output / ("Godot-" + filename)).write_bytes(content)
        godot.append({"file": "Godot-" + filename, "source": url, "git_blob": digest, "sha256": hashlib.sha256(content).hexdigest()})
    report = {"schema": 1, "release_approved": False,
              "scope": "npm lock non-dev candidates and Godot source notices; not exact binary inventory",
              "npm": records, "godot": godot}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("OZ_NPM_GODOT_NOTICE_REVIEW", json.dumps({"npm": len(records), "godot": len(godot)}))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--lock", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    build(a.lock, a.output)

if __name__ == "__main__":
    main()
