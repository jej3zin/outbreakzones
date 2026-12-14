"""Verify actual exported World save I/O across four independent processes.

Synthetic data in a fresh temporary directory only; never points at a user save.
"""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import subprocess
import tempfile

BODY = struct.Struct("<IIIIIIddII")
MAGIC = 0x4F5A5331

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def verify_record(path, generation, day, tick, x, y, zoom, schema=1):
    raw = path.read_bytes()
    require(len(raw) == 80, f"Wrong record size: {path.name}")
    require(hashlib.sha256(raw[:48]).digest() == raw[48:], f"Wrong digest: {path.name}")
    require(BODY.unpack(raw[:48]) == (MAGIC, schema, generation, 2701, day, tick, x, y, zoom, 1),
            f"Wrong record fields: {path.name}")
    return raw

def run(executable, logs):
    executable = executable.resolve(strict=True)
    require(executable.name in ("OzGame", "OzGame.exe"), "Expected native OzGame")
    require((executable.parent / "OzGame.pck").is_file(), "Missing PCK")
    logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="oz-native-world-") as tmp:
        root = Path(tmp)
        fixture = root / "oz-world-save-fixture-native"
        fixture.mkdir()
        env = dict(os.environ)
        env["OZ_WORLD_SAVE_FIXTURE"] = fixture.as_posix()
        for key, name in (("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),
                          ("XDG_CACHE_HOME","cache"),("APPDATA","appdata"),("LOCALAPPDATA","localappdata")):
            folder = root / name
            folder.mkdir()
            env[key] = str(folder)

        def launch(mode):
            log = (logs / f"world-native-save-{mode}.log").resolve()
            require(not log.exists(), "Refusing stale evidence log")
            result = subprocess.run([str(executable), "--headless", "--log-file", str(log),
                                     "--", "--oz-world", f"--oz-world-save-fixture={mode}"],
                                    cwd=executable.parent, env=env, capture_output=True,
                                    timeout=30, check=False)
            text = log.read_text(encoding="utf-8", errors="replace")
            require(result.returncode == 0, f"{mode}: exit {result.returncode}")
            require(f"OZ_NATIVE_SAVE_PASS {mode}" in text.splitlines(), f"{mode}: missing marker")
            require(not any("SCRIPT ERROR:" in line or line.startswith("ERROR:") for line in text.splitlines()),
                    f"{mode}: runtime error")
            print(f"NATIVE_SAVE_PROCESS {mode}: PASS")

        launch("write")
        first = fixture / "gen-00000001.ozsave"
        second = fixture / "gen-00000002.ozsave"
        original = verify_record(first, 1, 83, 99000, 208.0, 224.0, 2)
        newer = verify_record(second, 2, 364, 107999, -16.0, -16.0, 3)
        interrupted = fixture / "gen-00000003.ozsave.tmp-interrupted"
        interrupted.write_bytes(b"synthetic interrupted write")
        # A separately held directory models a live writer or an interrupted writer.
        # The native contender must not touch any generation or remove the guard.
        guard = fixture / "writer.pending"
        guard.mkdir()
        launch("blocked")
        require(guard.is_dir(), "Contender removed writer guard")
        require(first.read_bytes() == original and second.read_bytes() == newer, "Contender modified generations")
        require(not (fixture / "gen-00000003.ozsave").exists(), "Contender published a generation")
        require(len(list(fixture.iterdir())) == 4, "Unexpected contender staging files")
        guard.rmdir()
        launch("read")
        require(first.read_bytes() == original and second.read_bytes() == newer, "Read modified generations")
        damaged = bytearray(newer)
        damaged[24] ^= 1
        second.write_bytes(damaged)
        launch("recover")
        verify_record(fixture / "gen-00000003.ozsave", 3, 83, 99000, 208.0, 224.0, 2)
        require(first.read_bytes() == original and second.read_bytes() == damaged, "Recovery overwrote original evidence")
        require(interrupted.read_bytes() == b"synthetic interrupted write", "Staged write changed")
        require(len(list(fixture.iterdir())) == 4, "Unexpected files after recovery")
        # Independent mixed-schema fixture; never reuse the user's profile.
        fixture = root / "oz-world-save-fixture-upper"
        fixture.mkdir()
        env["OZ_WORLD_SAVE_FIXTURE"] = fixture.as_posix()
        launch("upper-write")
        first = fixture / "gen-00000001.ozsave"
        second = fixture / "gen-00000002.ozsave"
        original = verify_record(first, 1, 83, 99000, 208.0, 224.0, 2)
        upper = verify_record(second, 2, 83, 99000, 260.0, 228.0, 2, schema=2)
        launch("upper-read")
        require(first.read_bytes() == original and second.read_bytes() == upper, "Upper read modified saves")
        damaged = bytearray(upper)
        damaged[24] ^= 1
        second.write_bytes(damaged)
        launch("upper-recover")
        verify_record(fixture / "gen-00000003.ozsave", 3, 83, 99000, 260.0, 228.0, 2, schema=2)
        require(first.read_bytes() == original and second.read_bytes() == damaged, "Upper recovery overwrote saves")
        require(len(list(fixture.iterdir())) == 3, "Unexpected upper fixture files")
    print("OZ_NATIVE_UPPER_SAVE_CONTRACT_PASS")
    print("OZ_NATIVE_SAVE_CONTRACT_PASS")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("executable", type=Path)
    parser.add_argument("logs", type=Path)
    args = parser.parse_args()
    run(args.executable, args.logs)
