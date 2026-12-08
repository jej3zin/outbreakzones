#!/usr/bin/env python3
"""Read-only structural check of a committed OZ tree; never executes Legacy."""
import argparse
import subprocess
import sys

LEGACY_TREE = "2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6"
REQUIRED = (
    "README.md", "LICENSE", "AGENTS.md", "ROADMAP.md",
    "docs/VISION.md", "docs/GDD.md", "docs/TDD.md", "docs/ADD.md",
    "docs/PROTOCOLS.md", "docs/PERFORMANCE.md", "docs/TESTING.md",
    "docs/SECURITY.md", "docs/DECISIONS.md", "docs/LEGACY.md",
    "docs/FOUNDATION_BACKLOG.md",
    "OzGame", "OzLauncher", "OzAssets", "OzTools", "OzTests", "scripts",
)
DIRECTORIES = {"OzGame", "OzLauncher", "OzAssets", "OzTools", "OzTests", "scripts"}
OLD_ROOT = {
    "src", "src-tauri", "public", "game.html", "launcher.html", "launcher.js",
    "index.html", "netlify.toml", "package.json", "package-lock.json", "releases",
}

def git(*args):
    return subprocess.check_output(["git", *args], stderr=subprocess.PIPE).decode().strip()

def inspect(ref):
    sha = git("rev-parse", "--verify", "--end-of-options", ref + "^{commit}")
    entries = {}
    raw = subprocess.check_output(["git", "ls-tree", "-r", "-t", "-z", sha])
    for record in raw.split(b"\0"):
        if not record:
            continue
        header, name = record.split(b"\t", 1)
        mode, kind, oid = header.decode("ascii").split()
        entries[name.decode("utf-8", errors="surrogateescape")] = (mode, kind, oid)
    errors = []
    if entries.get("Legacy") != ("040000", "tree", LEGACY_TREE):
        errors.append("Legacy tree changed or missing")
    for path in REQUIRED:
        entry = entries.get(path)
        expected = {"040000"} if path in DIRECTORIES else {"100644", "100755"}
        if not entry or entry[0] not in expected:
            errors.append("Missing or invalid required path: " + path)
    for path in sorted(OLD_ROOT.intersection(entries)):
        errors.append("Legacy root path reintroduced: " + path)
    print("Commit:", sha)
    print("Legacy:", entries.get("Legacy", ("missing", "missing", "missing"))[2])
    for error in errors:
        print("FAIL:", error, file=sys.stderr)
    print("STRUCTURE:", "FAIL" if errors else "PASS")
    return int(bool(errors))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", default="HEAD")
    args = parser.parse_args()
    try:
        return inspect(args.ref)
    except (OSError, subprocess.CalledProcessError, ValueError) as error:
        print("Validation could not run:", error, file=sys.stderr)
        return 2

if __name__ == "__main__":
    sys.exit(main())
