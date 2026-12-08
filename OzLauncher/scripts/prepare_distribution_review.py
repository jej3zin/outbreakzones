"""Prepare distribution-review ZIPs; never mark them legally approved or sign."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tomllib
from urllib.request import urlopen
from zipfile import ZipFile, ZIP_DEFLATED

TARGETS = ("x86_64-unknown-linux-gnu", "x86_64-pc-windows-msvc")
REGISTRY = "registry+https://github.com/rust-lang/crates.io-index"
HEX = re.compile(r"[0-9a-f]{64}")
SLUG = re.compile(r"[a-zA-Z0-9_.+-]+")
MAX_NOTICE = 1024 * 1024
MAX_SOURCE = 32 * 1024 * 1024

def checked(root, name, digest):
    if not re.fullmatch(r"(?:texts/)?[a-zA-Z0-9_.-]+\.txt", name) or not HEX.fullmatch(digest):
        raise ValueError("Unexpected notice reference")
    path = root / name
    if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(root.resolve()):
        raise ValueError("Invalid notice path")
    if not 0 < path.stat().st_size <= MAX_NOTICE:
        raise ValueError("Invalid notice size")
    data = path.read_bytes()
    if not 0 < len(data) <= MAX_NOTICE or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Notice hash mismatch")
    return data

def fetch_source(name, version, digest):
    if not SLUG.fullmatch(name) or not SLUG.fullmatch(version) or not HEX.fullmatch(digest):
        raise ValueError("Invalid source identity")
    url = f"https://static.crates.io/crates/{name}/{name}-{version}.crate"
    with urlopen(url, timeout=30) as response:
        if response.geturl() != url:
            raise ValueError("Unexpected source redirect")
        data = response.read(MAX_SOURCE + 1)
    if not 0 < len(data) <= MAX_SOURCE or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Locked source hash mismatch")
    return data

def build(root, lock_path, output, download=fetch_source):
    root, output = Path(root), Path(output)
    lock = {(p["name"], p["version"], p.get("source")): p.get("checksum")
            for p in tomllib.loads(Path(lock_path).read_text(encoding="utf-8"))["package"]}
    rust = root / "oz-rust-notice-review"
    other = root / "oz-npm-godot-notice-review"
    npm_godot = json.loads((other / "report.json").read_text(encoding="utf-8"))
    summary = json.loads((rust / "SUMMARY.json").read_text(encoding="utf-8"))
    if npm_godot.get("release_approved") is not False or summary.get("release_approved") is not False:
        raise ValueError("Expected unapproved review reports")
    output.mkdir(parents=True, exist_ok=False)
    shared = {}
    for pkg in npm_godot["npm"]:
        for notice in pkg["notices"]:
            name = notice["file"]
            shared["npm-godot/" + name] = checked(other, name, notice["sha256"])
    for notice in npm_godot["godot"]:
        name = notice["file"]
        shared["npm-godot/" + name] = checked(other, name, notice["sha256"])
    shared["npm-godot/report.json"] = (other / "report.json").read_bytes()
    sources = {}
    counts = {}
    for target in TARGETS:
        raw = (rust / (target + ".json")).read_bytes()
        packages = json.loads(raw)
        metadata = summary["targets"][target]
        if metadata["without_text_or_incomplete_scan"] or len(packages) != metadata["dependencies"]:
            raise ValueError("Incomplete Rust notice review")
        files = dict(shared)
        files["rust/packages.json"] = raw
        seen = set()
        for pkg in packages:
            key = (pkg["name"], pkg["version"], pkg["source"])
            sha = pkg["crate_sha256"]
            if key in seen or key[2] != REGISTRY or not HEX.fullmatch(sha) or lock.get(key) != sha:
                raise ValueError("Unexpected locked dependency")
            seen.add(key)
            if not pkg["notices"]:
                raise ValueError("Missing candidate")
            for notice in pkg["notices"]:
                name = notice["file"]
                files["rust/" + name] = checked(rust, name, notice["sha256"])
            declaration = pkg["declared_license"] or ""
            if "MPL-" in declaration:
                if key not in sources:
                    payload = download(key[0], key[1], sha)
                    if not 0 < len(payload) <= MAX_SOURCE or hashlib.sha256(payload).hexdigest() != sha:
                        raise ValueError("Invalid corresponding source")
                    sources[key] = (sha, payload)
            elif any(x in declaration for x in ("GPL", "EPL", "CDDL", "OSL")):
                raise ValueError("New copyleft declaration requires review")
        counts[target] = len(packages)
        with ZipFile(output / ("NOTICE-REVIEW-" + target + ".zip"), "x", compression=ZIP_DEFLATED) as archive:
            archive.writestr("REVIEW-REQUIRED.txt", "Candidate notices only; not a complete or approved distribution package.\nReview actual linked/bundled components, source obligations and copyright notices before release.\n")
            for name, data in sorted(files.items()):
                archive.writestr(name, data)
    if not sources:
        raise ValueError("Expected MPL source set")
    with ZipFile(output / "MPL-SOURCE-REVIEW.zip", "x", compression=ZIP_DEFLATED) as archive:
        entries = []
        for (name, version, _), (digest, data) in sorted(sources.items()):
            filename = f"{name}-{version}.crate"
            archive.writestr(filename, data)
            entries.append({"name": name, "version": version, "sha256": digest, "file": filename,
                            "url": f"https://static.crates.io/crates/{name}/{filename}"})
        archive.writestr("SOURCE-INDEX.json", json.dumps(entries, indent=2) + "\n")
        archive.writestr("REVIEW-REQUIRED.txt", "Exact original registry source archives, not extracted or executed.\nConfirm correspondence to distributed binaries, any modifications, other license obligations, and source availability before release.\n")
    (output / "STATUS.json").write_text(json.dumps({"schema": 1, "release_approved": False,
          "rust_targets": counts, "mpl_source_archives": len(sources)}, indent=2) + "\n", encoding="utf-8")
    print("OZ_DISTRIBUTION_REVIEW", json.dumps({"targets": counts, "mpl_source_archives": len(sources)}))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--evidence-root", type=Path, required=True)
    p.add_argument("--lock", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    build(a.evidence_root, a.lock, a.output)

if __name__ == "__main__":
    main()
