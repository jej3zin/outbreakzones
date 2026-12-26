"""Package verified same-run native builds; no publication or execution."""
import hashlib
import importlib.util
import os
from pathlib import Path
import re
import stat
import sys
import tarfile
from stage_shelter_preview import EXECUTABLES, METADATA, verify as verify_shelter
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

def verify_world(folder, exe, revision):
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError("Invalid World directory")
    expected = {exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt"}
    if {p.name for p in folder.iterdir()} != expected | {"SHA256SUMS.txt"}:
        raise ValueError("Unexpected World inventory")
    for name in expected | {"SHA256SUMS.txt"}:
        regular(folder / name)
    if (folder / "SHA256SUMS.txt").stat().st_size > 4096 or (folder / "DEV-REVISION.txt").stat().st_size > 128:
        raise ValueError("Oversized World metadata")
    if (folder / "DEV-REVISION.txt").read_text(encoding="ascii").strip() != revision:
        raise ValueError("World revision mismatch")
    seen = set()
    for line in (folder / "SHA256SUMS.txt").read_text(encoding="ascii").splitlines():
        sha, name = line.split("  ", 1)
        if name not in expected or name in seen or not re.fullmatch("[0-9a-f]{64}", sha):
            raise ValueError("Invalid World inventory entry")
        if digest(folder / name) != sha:
            raise ValueError("World checksum mismatch")
        seen.add(name)
    if seen != expected:
        raise ValueError("Incomplete World inventory")
    return sorted(expected | {"SHA256SUMS.txt"})

def main():
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("revision")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--world", action="store_true")
    mode.add_argument("--outbreak", action="store_true")
    mode.add_argument("--survival", action="store_true")
    mode.add_argument("--shelter", action="store_true")
    args = parser.parse_args()
    root, out, revision = args.root, args.out, args.revision
    if not re.fullmatch("[0-9a-f]{40}", revision):
        raise ValueError("Invalid revision")
    source = Path(__file__).resolve().parents[1]
    spec = importlib.util.spec_from_file_location("dev_manifest", source / "OzLauncher/scripts/dev_manifest.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    # Validate every input before creating any archives. Separate complete
    # mode-bound inventories make installs unambiguous.
    prepared = []
    preview = args.world or args.outbreak or args.survival or args.shelter
    for platform in ("linux", "windows"):
        suffix = ".exe" if platform == "windows" else ""
        for app in ("OzGame", "OzLauncher"):
            folder = root / f"{app}-{platform}"
            exe = app + suffix
            if app == "OzGame" and args.shelter:
                verify_shelter(folder, platform, revision)
                other = root / f"OzGame-other-{platform}"
                other_names = verify_world(other, exe, revision)
                names = sorted({EXECUTABLES[platform], "OzGame.pck", "SHA256SUMS.txt"} | METADATA)
                for binary in (exe, "OzGame.pck"):
                    if digest(folder / binary) != digest(other / binary):
                        raise ValueError("Shelter and other modes differ in engine payload")
                files = [(folder / name, f"shelter/{name}") for name in names]
                files += [(other / name, f"other-modes/{name}") for name in other_names]
            elif app == "OzGame" and preview:
                files = [(folder / name, name) for name in verify_world(folder, exe, revision)]
            elif app == "OzGame":
                verify_game(folder, exe)
                files = [(folder / name, name) for name in (exe, "OzGame.pck")]
            else:
                if folder.is_symlink() or not folder.is_dir():
                    raise ValueError("Invalid Launcher directory")
                module.verify(folder, platform + "-x86_64", revision)
                names = (sorted(module.EXPECTED[platform + "-x86_64"] |
                                {module.MANIFEST, "SHA256SUMS.txt"}) if args.shelter else [exe])
                files = [(folder / name, name) for name in names]
            for p, _ in files:
                regular(p)
            prepared.append((platform, app, exe, files))
    out.mkdir(exist_ok=False)
    for platform, app, exe, files in prepared:
        with __import__("tempfile").TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            readme = tmp / ("INSTALL.txt" if preview else "LEIA-ME.txt")
            readme.write_text(
                f"{app} | {platform} x86_64\nRevision: {revision}\n"
                "Portable package; no installer or automatic updater.\n"
                "Linux: requires native libraries; launcher needs WebKitGTK 4.1.\n"
                "Windows: launcher requires WebView2.\n"
                "Keep OzGame and OzGame.pck together. Check SHA256SUMS.txt before execution.\n"
                "Checksums are not production signatures.\n"
                + ("World: verify outer signed archive inventory first, then the inner game SHA256SUMS.txt. "
                   "Copy the five verified game files into the launcher world-dev slot, not Foundation. "
                   "For direct launch use -- --oz-world. See LEIA-ME.txt in the game archive. "
                   "Keep Foundation installed separately. Back up saves; manual installation only.\n"
                   if args.world else "")
                + ("Outbreak 0.3.0: manual portable installation; Linux owner acceptance required before publication; "
                   "Windows graphical support experimental (native automated tests required).\n"
                   "Verify the outer signed inventory using an independently trusted public key, then the inner game SHA256SUMS.txt.\n"
                   "Copy the five original game files into versions/outbreak-dev; keep Foundation and World slots separate. "
                   "The same integrated game export supports all three modes; use a separate copy in each slot if desired.\n"
                   "Direct launch: Foundation without user arguments, World -- --oz-world, Outbreak -- --oz-outbreak. "
                   "See the game LEIA-ME.txt for controls. Back up saves; no automatic installer or updater.\n"
                   if args.outbreak else "")
                + ("Survival 0.4.0: manual portable DEV installation; Linux acceptance required before publication; "
                   "Windows graphical support experimental; native automated tests required.\n"
                   "Verify the outer signed inventory using an independently trusted public key, then the inner game SHA256SUMS.txt.\n"
                   "Copy the five original game files into versions/survival-dev; preserve Foundation, World and Outbreak slots. "
                   "All four modes are supported by the same integrated game export.\n"
                   "Direct launch: Foundation without user arguments, World -- --oz-world, Outbreak -- --oz-outbreak, "
                   "Survival -- --oz-outbreak --oz-survival. G collect, 1 eat, 2 drink, 3 bandage, H sleep/wake, F5/F9.\n"
                   "Linux/NVIDIA fallback if VSync causes stalls: --disable-vsync --max-fps 60 before --. "
                   "VSync remains enabled by default. Back up saves; no automatic migration, installer or updater.\n"
                   if args.survival else "")
                + ("Shelter 0.5.0: manual portable DEV candidate; Linux acceptance required; "
                   "Windows graphical support experimental; native automated tests required.\n"
                   "Verify the outer signed inventory using an independently trusted public key before extraction. "
                   "Verify each inner SHA256SUMS.txt separately.\n"
                   "Game archive: shelter/ contains the six exact mode-bound files; copy ONLY those six to versions/shelter-dev. "
                   "other-modes/ contains the five exact game files for separate Foundation, World, Outbreak and Survival slots. "
                   "Do not mix inventories or copy INSTALL.txt, LICENSE or REVISION.txt into a strict game slot.\n"
                   "Launcher archive: retain the exact manifest and checksum list for verification; run OzLauncher separately. "
                   "Local repair of Shelter requires an independently verified source and its pinned checksum; never use an untrusted reference.\n"
                   "Direct launch: Foundation without user arguments, World -- --oz-world, Outbreak -- --oz-outbreak, "
                   "Survival -- --oz-outbreak --oz-survival, Shelter -- --oz-outbreak --oz-shelter.\n"
                   "Linux/NVIDIA fallback if VSync causes stalls: --disable-vsync --max-fps 60 before --. "
                   "Back up all saves; Shelter may write schema 28. Rollback requires a compatible older backup. "
                   "No automatic updater or installer.\n"
                   if args.shelter else ""), encoding="utf-8")
            files += [(readme, readme.name), (source / "LICENSE", "LICENSE")]
            provenance = tmp / "REVISION.txt"
            provenance.write_text(revision + "\n", encoding="ascii")
            files.append((provenance, provenance.name))
            name = f"{app}-{platform}-x86_64"
            if platform == "linux":
                with tarfile.open(out / (name + ".tar.gz"), "w:gz") as archive:
                    for p, arcname in files:
                        info = archive.gettarinfo(str(p), arcname=arcname)
                        info.mode = 0o755 if p.name == exe else 0o644
                        with p.open("rb") as f:
                            archive.addfile(info, f)
            else:
                with zipfile.ZipFile(out / (name + ".zip"), "w", zipfile.ZIP_DEFLATED) as archive:
                    for p, arcname in files:
                        archive.write(p, arcname)
    packages = sorted(out.iterdir())
    if len(packages) != 4:
        raise ValueError("Expected four packages")
    (out / "SHA256SUMS.txt").write_text("".join(f"{digest(p)}  {p.name}\n" for p in packages), encoding="ascii")

if __name__ == "__main__":
    main()
