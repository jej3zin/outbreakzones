"""Target-filtered Cargo dependency reachability and license evidence (not legal clearance)."""
import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import tomllib

MAX_FILE_BYTES = 1024 * 1024
MAX_VISITED_FILES = 50000
PREFIXES = ("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT")
TARGETS = ("x86_64-unknown-linux-gnu", "x86_64-pc-windows-msvc")

def reachable(metadata):
    packages = {p["id"]: p for p in metadata["packages"]}
    graph = {n["id"]: n for n in metadata["resolve"]["nodes"]}
    root = metadata["resolve"]["root"]
    if root not in packages or root not in graph:
        raise ValueError("Expected a single resolved launcher root")
    seen, pending = set(), [root]
    while pending:
        current = pending.pop()
        if current in seen:
            continue
        if current not in graph or current not in packages:
            raise ValueError("Incomplete resolved graph")
        seen.add(current)
        for edge in graph[current]["deps"]:
            kinds = edge["dep_kinds"]
            if not kinds:
                raise ValueError("Missing dependency kind")
            if any(k["kind"] != "dev" for k in kinds):
                pending.append(edge["pkg"])
    return [packages[p] for p in sorted(seen) if p != root and packages[p].get("source")]

def candidates(package):
    root = Path(package["manifest_path"]).parent.resolve()
    files = set()
    skipped = []
    def add(path):
        if path.is_symlink() or not path.is_file():
            return
        resolved = path.resolve()
        if not resolved.is_relative_to(root):
            return
        if resolved.stat().st_size > MAX_FILE_BYTES:
            skipped.append(str(resolved.relative_to(root)))
            return
        files.add(resolved)
    for path in root.iterdir():
        if path.name.upper().startswith(PREFIXES):
            add(path)
    if package.get("license_file"):
        add(root / package["license_file"])
    visited, truncated = 0, False
    if not files:
        for directory, dirs, names in os.walk(root, followlinks=False):
            dirs[:] = sorted(d for d in dirs if not (Path(directory) / d).is_symlink())
            for name in sorted(names):
                visited += 1
                if visited > MAX_VISITED_FILES:
                    truncated = True
                    break
                if name.upper().startswith(PREFIXES):
                    add(Path(directory) / name)
            if truncated:
                break
    return root, sorted(files), sorted(set(skipped)), truncated

def review(metadata, locked, target, output):
    output.mkdir(parents=True, exist_ok=False)
    notices = output / "notices"
    notices.mkdir()
    packages = sorted(reachable(metadata), key=lambda p: (p["name"], p["version"], p["id"]))
    records = []
    for index, p in enumerate(packages):
        key = (p["name"], p["version"], p["source"])
        if key not in locked or not locked[key].get("checksum"):
            raise ValueError(f"Unlocked or unchecked dependency: {p['name']}")
        root, files, skipped, truncated = candidates(p)
        evidence = []
        for number, path in enumerate(files):
            payload = path.read_bytes()
            if len(payload) > MAX_FILE_BYTES:
                raise ValueError("Notice grew during collection")
            relative = Path("notices") / f"{index:04d}-{number:03d}.txt"
            (output / relative).write_bytes(payload)
            evidence.append({"source_path": path.relative_to(root).as_posix(),
                             "evidence_path": relative.as_posix(),
                             "sha256": hashlib.sha256(payload).hexdigest(),
                             "size": len(payload)})
        records.append({"name": p["name"], "version": p["version"], "source": p["source"],
                        "checksum": locked[key]["checksum"], "declared_license": p.get("license"),
                        "license_file": p.get("license_file"), "candidates": evidence,
                        "oversized_candidates": skipped, "scan_truncated": truncated})
    missing = [f"{r['name']} {r['version']}" for r in records if not r["candidates"]]
    declarations = Counter(r["declared_license"] or ("license-file" if r["license_file"] else "MISSING") for r in records)
    report = {"schema": 1, "target": target,
              "scope": "Cargo metadata target-filtered normal/build graph, not exact shipped binary contents",
              "dependencies": records, "license_declarations": dict(sorted(declarations.items())),
              "missing_notice_candidates": missing,
              "summary": {"reachable_external": len(records),
                          "with_notice_candidates": len(records) - len(missing),
                          "without_notice_candidates": len(missing),
                          "missing_declarations": declarations.get("MISSING", 0),
                          "truncated_scans": sum(r["scan_truncated"] for r in records),
                          "oversized_candidates": sum(len(r["oversized_candidates"]) for r in records)}}
    (output / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("OZ_LICENSE_TARGET", target, json.dumps(report["summary"], sort_keys=True))
    print("OZ_LICENSE_UNRESOLVED", target, json.dumps(missing, ensure_ascii=False))
    if report["summary"]["missing_declarations"]:
        raise SystemExit("License declarations missing")
    return report

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--metadata", type=Path, required=True)
    parser.add_argument("--lock", type=Path, required=True)
    parser.add_argument("--target", choices=TARGETS, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    metadata = json.loads(args.metadata.read_text(encoding="utf-8"))
    lock = tomllib.loads(args.lock.read_text(encoding="utf-8"))
    locked = {(p["name"], p["version"], p.get("source")): p for p in lock["package"]}
    review(metadata, locked, args.target, args.output)

if __name__ == "__main__":
    main()
