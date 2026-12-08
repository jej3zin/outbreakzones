"""Consolidate checked Rust notice candidates, not a legal clearance or release."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tomllib

TARGETS = ("x86_64-unknown-linux-gnu", "x86_64-pc-windows-msvc")
HEX = re.compile(r"[0-9a-f]{64}")
REGISTRY = "registry+https://github.com/rust-lang/crates.io-index"
MPL_SHA1 = "ee6256cdb62a765749a71aae3abea32884301cd1"
SELECTORS_SHA = "8322aebea94a6cc288ff884e8a49bdbceef60206c400c6c46d22e62fc4fd91a6"
LIMIT = 1024 * 1024

def read_report(path):
    return json.loads(path.read_text(encoding="utf-8"))

def checked_bytes(root, relative, digest, size):
    if not isinstance(relative, str) or not re.fullmatch(r"(?:notices/)?[A-Za-z0-9_.-]+\.txt", relative):
        raise ValueError("Invalid notice path")
    if type(size) is not int or not 0 < size <= LIMIT or not HEX.fullmatch(digest):
        raise ValueError("Invalid notice metadata")
    path = root / relative
    if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(root.resolve()):
        raise ValueError("Invalid notice file")
    if path.stat().st_size != size:
        raise ValueError("Notice size mismatch")
    data = path.read_bytes()
    if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Notice digest mismatch")
    return data

def build(root, lock_path, mpl_path, output):
    lock = {(p["name"], p["version"], p.get("source")): p.get("checksum")
            for p in tomllib.loads(lock_path.read_text(encoding="utf-8"))["package"]}
    upstream_root = root / "oz-upstream-license-evidence"
    upstream = read_report(upstream_root / "report.json")
    by_key = {}
    for p in upstream["packages"]:
        key = (p["name"], p["version"], REGISTRY)
        if key in by_key or lock.get(key) != p["crate_sha256"]:
            raise ValueError("Upstream package identity mismatch")
        by_key[key] = p
    mpl = mpl_path.read_bytes()
    if hashlib.sha1(b"blob " + str(len(mpl)).encode() + b"\0" + mpl).hexdigest() != MPL_SHA1:
        raise ValueError("MPL reference text differs from pinned upstream blob")
    output.mkdir(parents=True, exist_ok=False)
    texts = output / "texts"
    texts.mkdir()
    def preserve(data):
        sha = hashlib.sha256(data).hexdigest()
        path = texts / (sha + ".txt")
        if not path.exists():
            path.write_bytes(data)
        return "texts/" + path.name
    summaries = {}
    for target in TARGETS:
        source = root / ("oz-license-target-" + target)
        report = read_report(source / "report.json")
        if report["target"] != target:
            raise ValueError("Target report mismatch")
        seen, records, unresolved = set(), [], []
        for p in report["dependencies"]:
            key = (p["name"], p["version"], p["source"])
            if key in seen or not HEX.fullmatch(p["checksum"]) or lock.get(key) != p["checksum"]:
                raise ValueError("Target package identity mismatch")
            seen.add(key)
            entry = {"name": key[0], "version": key[1], "source": key[2],
                     "crate_sha256": p["checksum"], "declared_license": p["declared_license"],
                     "license_file": p["license_file"], "notices": []}
            for n in p["candidates"]:
                data = checked_bytes(source, n["evidence_path"], n["sha256"], n["size"])
                entry["notices"].append({"kind": "crate_candidate", "source_path": n["source_path"], "file": preserve(data), "sha256": n["sha256"]})
            if not entry["notices"] and key in by_key:
                u = by_key[key]
                if u["declared_license"] != p["declared_license"]:
                    raise ValueError("Conflicting license declaration")
                for n in u["candidate_texts"]:
                    data = checked_bytes(upstream_root, n["evidence"], n["sha256"], n["size"])
                    entry["notices"].append({"kind": "upstream_candidate", "url": n["url"], "file": preserve(data), "sha256": n["sha256"]})
            if not entry["notices"] and key == ("selectors", "0.41.0", REGISTRY) and p["checksum"] == SELECTORS_SHA and p["declared_license"] == "MPL-2.0":
                entry["notices"].append({"kind": "reference_license_not_upstream_notice",
                    "url": "https://github.com/spdx/license-list-data/blob/8a04f0303d95c4f932210b118588c662665bd383/text/MPL-2.0.txt",
                    "file": preserve(mpl), "sha256": hashlib.sha256(mpl).hexdigest()})
                entry["corresponding_source"] = "https://static.crates.io/crates/selectors/selectors-0.41.0.crate"
                entry["source_revision"] = "https://github.com/servo/stylo/tree/34d25f741765a0bdb894f8271852e633299352d8/selectors"
                entry["review_required"] = "MPL source availability and preserved source notices; upstream license file absent."
            if not entry["notices"] or p["scan_truncated"] or p["oversized_candidates"] or not (p["declared_license"] or p["license_file"]):
                unresolved.append(key[0] + " " + key[1])
            records.append(entry)
        if len(records) != report["summary"]["reachable_external"]:
            raise ValueError("Incomplete target report")
        summaries[target] = {"dependencies": len(records), "without_text_or_incomplete_scan": unresolved,
                             "reference_license_only": sum(any(n["kind"] == "reference_license_not_upstream_notice" for n in p["notices"]) for p in records)}
        (output / (target + ".json")).write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (output / "SUMMARY.json").write_text(json.dumps({"schema": 1, "scope": "Rust target normal/build graph candidate evidence only", "release_approved": False, "targets": summaries}, indent=2) + "\n", encoding="utf-8")
    (output / "README.txt").write_text("REVIEW ONLY: candidate texts, not legal clearance or exact binary inventory.\nMPL-2.0 reference text is not an upstream selectors notice. Preserve source notices and arrange corresponding source availability before distribution.\nReview all candidates, npm, Godot and native libraries separately. Do not publish this as a complete third-party notice package.\n", encoding="utf-8")
    print("OZ_RUST_NOTICE_REVIEW", json.dumps(summaries, sort_keys=True))
    if any(s["without_text_or_incomplete_scan"] for s in summaries.values()):
        raise ValueError("Unresolved notice candidates")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence-root", type=Path, required=True)
    parser.add_argument("--lock", type=Path, required=True)
    parser.add_argument("--mpl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    build(args.evidence_root, args.lock, args.mpl, args.output)

if __name__ == "__main__":
    main()
