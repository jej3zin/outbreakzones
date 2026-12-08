"""Inventory declared dependency licenses, not a legal clearance or SBOM attestation."""
import argparse
import hashlib
import json
from pathlib import Path
import tomllib

def inventory(root: Path, metadata_path: Path) -> dict:
    npm = json.loads((root / "package-lock.json").read_text(encoding="utf-8"))
    cargo = tomllib.loads((root / "src-tauri/Cargo.lock").read_text(encoding="utf-8"))
    metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    nodes = {p["id"]: p for p in metadata["packages"]}
    packages = {(p["name"], p["version"], p.get("source")): p for p in nodes.values()}
    npm_rows = []
    for path, entry in sorted(npm["packages"].items()):
        if not path:
            continue
        npm_rows.append({"path": path, "version": entry.get("version"),
                         "declared_license": entry.get("license"), "integrity": entry.get("integrity"),
                         "resolved": entry.get("resolved"), "dev": bool(entry.get("dev")),
                         "optional": bool(entry.get("optional")), "has_install_script": bool(entry.get("hasInstallScript"))})
    rust_rows = []
    for locked in sorted(cargo["package"], key=lambda x: (x["name"], x["version"], x.get("source", ""))):
        if not locked.get("source"):
            continue
        entry = packages.get((locked["name"], locked["version"], locked["source"]))
        files = []
        if entry:
            root_dir = Path(entry["manifest_path"]).parent
            for file in sorted(root_dir.iterdir()):
                if file.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT")) and file.is_file() and not file.is_symlink():
                    files.append({"name": file.name, "sha256": hashlib.sha256(file.read_bytes()).hexdigest()})
            custom = entry.get("license_file")
            if custom:
                candidate = (root_dir / custom).resolve()
                if candidate.is_relative_to(root_dir.resolve()) and candidate.is_file():
                    relative = candidate.relative_to(root_dir.resolve()).as_posix()
                    if not any(f["name"] == relative for f in files):
                        files.append({"name": relative, "sha256": hashlib.sha256(candidate.read_bytes()).hexdigest()})
        rust_rows.append({"name": locked["name"], "version": locked["version"], "source": locked["source"],
                          "checksum": locked.get("checksum"), "metadata_present": entry is not None,
                          "declared_license": entry.get("license") if entry else None,
                          "license_file": entry.get("license_file") if entry else None, "notice_files": files})
    chrono_ids = {p["id"] for p in nodes.values() if p["name"] == "chrono"}
    chrono_parents = sorted({nodes[n["id"]]["name"] + " " + nodes[n["id"]]["version"]
                            for n in (metadata.get("resolve") or {}).get("nodes", [])
                            if n["id"] in nodes and chrono_ids.intersection(n.get("dependencies", []))})
    return {"schema": 1, "scope": "locked dependency metadata, all targets where resolved; not distribution clearance",
            "npm": npm_rows, "rust": rust_rows, "chrono_direct_dependents": chrono_parents,
            "summary": {"npm_count": len(npm_rows), "rust_count": len(rust_rows),
                        "npm_missing_license": sum(not p["declared_license"] for p in npm_rows),
                        "npm_missing_integrity": sum(not p["integrity"] for p in npm_rows),
                        "rust_missing_metadata": sum(not p["metadata_present"] for p in rust_rows),
                        "rust_missing_license_declaration": sum(not (p["declared_license"] or p["license_file"]) for p in rust_rows),
                        "rust_missing_checksum": sum(not p["checksum"] for p in rust_rows),
                        "rust_with_notice_files": sum(bool(p["notice_files"]) for p in rust_rows)}}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--metadata", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = inventory(args.root, args.metadata)
    args.output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("OZ_LICENSE_INVENTORY", json.dumps(report["summary"], sort_keys=True))
    print("OZ_CHRONO_PARENTS", json.dumps(report["chrono_direct_dependents"]))
    # Missing declarations/metadata are reported explicitly; no invented licensing.
    # Missing integrity or unexpected lock graph is a hard technical failure.
    s = report["summary"]
    if s["npm_missing_integrity"] or s["rust_missing_checksum"] or s["rust_missing_metadata"]:
        raise SystemExit("Incomplete dependency evidence")

if __name__ == "__main__":
    main()
