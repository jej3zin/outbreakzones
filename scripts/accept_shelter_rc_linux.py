"""Validate a reviewed Shelter 0.5.0 DEV artifact and prepare an isolated Linux profile.

Unsigned CI artifacts are not production signatures. Obtain the exact revision
and manifest SHA-256 independently from the reviewed Actions run before use.
No download, installer, elevated privileges or access to existing game saves.
"""
import argparse
import importlib.util
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

from package_release import digest, regular, verify_world, NOTICE_BY_PLATFORM, MPL_SOURCE, NOTICE_README
from stage_shelter_preview import METADATA, verify as verify_shelter

REPO = Path(__file__).resolve().parents[1]
GAME = {"OzGame", "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt", "SHA256SUMS.txt"}
SHELTER = GAME | {"DEV-MODE.txt"}
LAUNCHER = {"OzLauncher", "LEIA-ME.txt", "Cargo.lock", "package-lock.json", "DEV-MANIFEST.json", "SHA256SUMS.txt"}
EXTRA = {"INSTALL.txt", "LICENSE", "REVISION.txt"}
OUTER = {
    "OzGame-linux-x86_64.tar.gz", "OzGame-windows-x86_64.zip",
    "OzLauncher-linux-x86_64.tar.gz", "OzLauncher-windows-x86_64.zip",
    "NOTICE-REVIEW-x86_64-unknown-linux-gnu.zip",
    "NOTICE-REVIEW-x86_64-pc-windows-msvc.zip", "MPL-SOURCE-REVIEW.zip",
}


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def verify_outer(assets, expected_hash):
    require(not assets.is_symlink() and assets.is_dir(), "Invalid asset directory")
    require({p.name for p in assets.iterdir()} == OUTER | {"SHA256SUMS.txt"},
            "Expected exact unsigned candidate inventory")
    sums = assets / "SHA256SUMS.txt"
    regular(sums)
    require(sums.stat().st_size <= 4096 and digest(sums) == expected_hash,
            "Outer manifest does not match independently supplied SHA-256")
    seen = set()
    for line in sums.read_text(encoding="ascii").splitlines():
        sha, name = line.split("  ", 1)
        require(name in OUTER and name not in seen and re.fullmatch("[0-9a-f]{64}", sha),
                "Invalid outer checksum entry")
        regular(assets / name)
        require(digest(assets / name) == sha, f"Bad asset checksum: {name}")
        seen.add(name)
    require(seen == OUTER, "Incomplete outer manifest")


def extract_exact(archive, dest, names):
    """Extract only exact regular-file entries; no traversal, links, or overwrites."""
    dest.mkdir(exist_ok=False)
    seen = set()
    total = 0
    with tarfile.open(archive, "r:gz") as opened:
        for member in opened:
            require(member.name in names and member.name not in seen and member.isfile(),
                    f"Unexpected archive entry: {member.name}")
            total += member.size
            require(member.size > 0 and total <= 2 * 1024**3, "Invalid archive size")
            target = dest / member.name
            target.parent.mkdir(parents=True, exist_ok=True)
            with opened.extractfile(member) as source, target.open("xb") as out:
                shutil.copyfileobj(source, out)
            require(target.stat().st_size == member.size, "Truncated archive file")
            if target.name in {"OzGame", "OzLauncher"}:
                target.chmod(0o700)
            seen.add(member.name)
    require(seen == names, "Incomplete archive")


def verify_and_stage(assets, root, revision):
    game = root / "game"
    launcher = root / "launcher-archive"
    # Historical DEV packages omitted embedded notices. Current packages use an exact extra set.
    embedded = {NOTICE_BY_PLATFORM["linux"], MPL_SOURCE, NOTICE_README}
    with tarfile.open(assets / "OzGame-linux-x86_64.tar.gz", "r:gz") as archive:
        has_notices = bool(embedded & set(archive.getnames()))
    extras = EXTRA | embedded if has_notices else EXTRA
    extract_exact(assets / "OzGame-linux-x86_64.tar.gz", game,
                  extras | {f"shelter/{n}" for n in SHELTER} | {f"other-modes/{n}" for n in GAME})
    extract_exact(assets / "OzLauncher-linux-x86_64.tar.gz", launcher, LAUNCHER | extras)
    for folder in (game, launcher):
        if has_notices:
            for name in embedded - {NOTICE_README}:
                require(digest(folder / name) == digest(assets / name), "Embedded notice mismatch")
        require((folder / "REVISION.txt").read_bytes() == (revision + "\n").encode(),
                "Archive revision mismatch")
    verify_shelter(game / "shelter", "linux", revision)
    verify_world(game / "other-modes", "OzGame", revision)
    for name in ("OzGame", "OzGame.pck"):
        require(digest(game / "shelter" / name) == digest(game / "other-modes" / name),
                "Mismatched game export")
    exact_launcher = root / "launcher"
    exact_launcher.mkdir()
    for name in LAUNCHER:
        shutil.copy2(launcher / name, exact_launcher / name)
    spec = importlib.util.spec_from_file_location("dev_manifest", REPO / "OzLauncher/scripts/dev_manifest.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.verify(exact_launcher, "linux-x86_64", revision)
    app = root / "data/com.outbreakzones.ozlauncher"
    for slot in ("foundation", "world-dev", "outbreak-dev", "survival-dev", "shelter-dev"):
        shutil.copytree(game / ("shelter" if slot == "shelter-dev" else "other-modes"),
                        app / "versions" / slot)
    shutil.copytree(game / "shelter", app / "repair-source/versions/shelter-dev")
    return game, exact_launcher


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets", type=Path)
    parser.add_argument("revision")
    parser.add_argument("manifest_sha256")
    parser.add_argument("--play", action="store_true", help="Open the isolated Launcher after headless checks")
    args = parser.parse_args()
    require(os.uname().sysname == "Linux" and os.uname().machine == "x86_64" and os.geteuid() != 0,
            "Run on Linux x86_64 as a normal user")
    require(re.fullmatch("[0-9a-f]{40}", args.revision) and re.fullmatch("[0-9a-f]{64}", args.manifest_sha256),
            "Expected exact revision and reviewed SHA-256")
    verify_outer(args.assets, args.manifest_sha256)
    root = Path(tempfile.mkdtemp(prefix="OZ-05-RC-", dir=Path.home()))
    print(f"Ambiente isolado preservado: {root}", flush=True)
    game, launcher = verify_and_stage(args.assets, root, args.revision)
    env = os.environ.copy()
    if not env.get("XAUTHORITY") and (Path.home() / ".Xauthority").is_file():
        env["XAUTHORITY"] = str(Path.home() / ".Xauthority")
    for key, folder in (("HOME", "home"), ("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"),
                        ("XDG_CACHE_HOME", "cache"), ("XDG_STATE_HOME", "state")):
        (root / folder).mkdir(exist_ok=True)
        env[key] = str(root / folder)
    cases = [
        ("foundation", [], {"OZ_CORE_READY"}),
        ("world", ["--oz-world"], {"OZ_WORLD_READY"}),
        ("outbreak", ["--oz-outbreak"], {"OZ_OUTBREAK_READY"}),
        ("survival", ["--oz-outbreak", "--oz-survival"], {"OZ_OUTBREAK_READY", "OZ_SURVIVAL_READY"}),
        ("shelter", ["--oz-outbreak", "--oz-shelter"], {"OZ_OUTBREAK_READY", "OZ_SHELTER_READY"}),
    ]
    markers = set().union(*(case[2] for case in cases))
    for name, flags, expected in cases:
        folder = game / ("shelter" if name == "shelter" else "other-modes")
        log = root / f"{name}.log"
        command = [str(folder / "OzGame"), "--headless", "--quit-after", "120", "--", *flags]
        # Per-mode smoke profile independent even from the interactive Launcher.
        smoke_env = env | {"XDG_DATA_HOME": str(root / "smoke" / name)}
        with log.open("w") as output:
            subprocess.run(command, cwd=folder, env=smoke_env, stdout=output, stderr=subprocess.STDOUT,
                           check=True, timeout=90)
        lines = log.read_text(errors="replace").splitlines()
        require(expected <= set(lines), f"Missing readiness: {log}")
        # Core can also be emitted by a shared boot; other mode markers may not.
        require(not ((set(lines) & markers) - expected - {"OZ_CORE_READY"}), f"Unexpected mode: {log}")
        require(not any("SCRIPT ERROR:" in line or line.startswith("ERROR:") for line in lines),
                f"Runtime error: {log}")
        print(f"OZ_RC_NATIVE_PASS {name}", flush=True)
    print("OZ_SHELTER_RC_LINUX_NATIVE_PASS 5/5", flush=True)
    print("SHA-256 da referência verificada para reparo:",
          digest(game / "shelter/SHA256SUMS.txt"), flush=True)
    if args.play:
        subprocess.run([str(launcher / "OzLauncher")], cwd=launcher, env=env, check=True)
    else:
        print("Para homologação gráfica, repita com --play. Nenhum save real foi alterado.")


if __name__ == "__main__":
    main()
