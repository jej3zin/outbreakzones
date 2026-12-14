"""Reject inconsistent World candidate metadata and mismatched release tags."""
import json
import os
from pathlib import Path
import re
import tomllib

def versions(root):
    launcher = root / "OzLauncher"
    lock = json.loads((launcher / "package-lock.json").read_text())
    cargo = tomllib.loads((launcher / "src-tauri/Cargo.lock").read_text())
    roots = [p["version"] for p in cargo["package"] if p["name"] == "ozlauncher"]
    game = re.findall(r'^config/version="([^"]+)"$', (root / "OzGame/project.godot").read_text(), re.M)
    return game + [
        json.loads((launcher / "package.json").read_text())["version"],
        lock["version"], lock["packages"][""]["version"],
        tomllib.loads((launcher / "src-tauri/Cargo.toml").read_text())["package"]["version"],
        json.loads((launcher / "src-tauri/tauri.conf.json").read_text())["version"],
    ] + roots

def main():
    values = versions(Path(__file__).resolve().parents[1])
    if len(values) != 7 or set(values) != {"0.2.0"}:
        raise ValueError(f"World candidate version mismatch: {values}")
    if os.environ.get("GITHUB_REF_TYPE") == "tag" and os.environ.get("GITHUB_REF_NAME") != "v0.2.0":
        raise ValueError("World candidate may only publish the exact v0.2.0 tag")
    print("OZ_WORLD_VERSION_PASS", values[0])

if __name__ == "__main__":
    main()
