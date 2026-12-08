#!/usr/bin/env python3
"""Read-only development toolchain preflight. No install, no network."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

def probe(label, command, pattern, expected=None):
    binary = shutil.which(command[0])
    if not binary:
        return {"tool": label, "status": "missing", "expected": expected}
    try:
        result = subprocess.run([binary, *command[1:]], capture_output=True,
                                text=True, timeout=15, check=False)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return {"tool": label, "status": "error", "error": str(exc)}
    output = (result.stdout + "\n" + result.stderr).strip()
    match = re.search(pattern, output)
    version = match.group(1) if match else None
    status = ("error" if result.returncode or not version else
              "mismatch" if expected is not None and version != expected else "pass")
    return {"tool": label, "status": status, "version": version,
            "expected": expected, "exit_code": result.returncode, "path": binary}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=None, help="Existing Godot executable name or path")
    args = parser.parse_args()
    config = json.loads((ROOT / "toolchain.json").read_text(encoding="utf-8"))["tools"]
    godot = args.godot or next((n for n in ("godot", "godot4", "godot.exe") if shutil.which(n)), "godot")
    results = [
        probe("Godot", [godot, "--version"], r"^(\d+\.\d+\.\d+\.stable)(?:\.|\s|$)", config["godot"]["version"] + ".stable"),
        probe("Node", ["node", "--version"], r"^v(\d+\.\d+\.\d+)", config["node"]["version"]),
        probe("Rust", ["rustc", "--version"], r"^rustc (\d+\.\d+\.\d+)", config["rust"]["version"]),
        probe("Cargo", ["cargo", "--version"], r"^cargo (\d+\.\d+\.\d+)"),
        probe("Git", ["git", "--version"], r"git version (\d+\.\d+\.\d+)"),
    ]
    # npm is a batch wrapper on Windows; inspect via cmd.exe there.
    npm = ["cmd.exe", "/d", "/c", "npm", "--version"] if os.name == "nt" else ["npm", "--version"]
    results.append(probe("npm", npm, r"^(\d+\.\d+\.\d+)"))
    print(json.dumps({"platform": sys.platform, "python": sys.version.split()[0],
                      "checks": results, "export_templates": "not_verified",
                      "native_dependencies": "not_verified"}, indent=2, ensure_ascii=False))
    return 0 if all(item["status"] == "pass" for item in results) else 1

if __name__ == "__main__":
    sys.exit(main())
