"""Package verified same-run native builds; no publication or execution."""
import hashlib
import importlib.util
import os
from pathlib import Path
import re
import stat
import sys
import tarfile
import zipfile

def digest(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def regular(p):
    if not stat.S_ISREG(p.lstat().st_mode) or not p.stat().st_size:
        raise ValueError(f"Invalid file: {p}")

def verify_game(folder, exe):
    expected = {exe, "OzGame.pck"}
    if {p.name for p in folder.iterdir()} != expected | {"SHA256SUMS.txt", "LEIA-ME.txt"}:
        raise ValueError("Unexpected game inventory")
    seen = set()
    for line in (folder / "SHA256SUMS.txt").read_text().splitlines():
        sha, name = line.split("  ", 1)
        if name not in expected or name in seen:
            raise ValueError("Invalid game manifest")
        regular(folder / name)
        if digest(folder / name) != sha:
            raise ValueError("Game checksum mismatch")
        seen.add(name)
    if seen != expected:
        raise ValueError("Incomplete game manifest")

def main():
    root, out, revision = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    if not re.fullmatch("[0-9a-f]{40}", revision):
        raise ValueError("Invalid revision")
    source = Path(__file__).resolve().parents[1]
    spec = importlib.util.spec_from_file_location("dev_manifest", source / "OzLauncher/scripts/dev_manifest.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    out.mkdir(exist_ok=False)
    for platform in ("linux", "windows"):
        suffix = ".exe" if platform == "windows" else ""
        for app in ("OzGame", "OzLauncher"):
            folder = root / f"{app}-{platform}"
            exe = app + suffix
            if app == "OzGame":
                verify_game(folder, exe)
            else:
                module.verify(folder, platform + "-x86_64", revision)
            files = [folder / exe]
            if app == "OzGame":
                files.append(folder / "OzGame.pck")
            for p in files:
                regular(p)
            with __import__("tempfile").TemporaryDirectory() as tmp:
                tmp = Path(tmp)
                readme = tmp / "LEIA-ME.txt"
                readme.write_text(
                    f"{app} | {platform} x86_64\nRevision: {revision}\n"
                    "Portable package; no installer or automatic updater.\n"
                    "Linux: requires native libraries; launcher needs WebKitGTK 4.1.\n"
                    "Windows: launcher requires WebView2.\n"
                    "Keep OzGame and OzGame.pck together. Check SHA256SUMS.txt before execution.\n"
                    "Checksums are not production signatures.\n", encoding="utf-8")
                files += [readme, source / "LICENSE"]
                provenance = tmp / "REVISION.txt"
                provenance.write_text(revision + "\n", encoding="ascii")
                files.append(provenance)
                name = f"{app}-{platform}-x86_64"
                if platform == "linux":
                    with tarfile.open(out / (name + ".tar.gz"), "w:gz") as archive:
                        for p in files:
                            info = archive.gettarinfo(str(p), arcname=p.name)
                            info.mode = 0o755 if p.name == exe else 0o644
                            with p.open("rb") as f:
                                archive.addfile(info, f)
                else:
                    with zipfile.ZipFile(out / (name + ".zip"), "w", zipfile.ZIP_DEFLATED) as archive:
                        for p in files:
                            archive.write(p, p.name)
    packages = sorted(out.iterdir())
    if len(packages) != 4:
        raise ValueError("Expected four packages")
    (out / "SHA256SUMS.txt").write_text("".join(f"{digest(p)}  {p.name}\n" for p in packages), encoding="ascii")

if __name__ == "__main__":
    main()
