"""Verify isolated Survival native schema-4 saves across processes."""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import subprocess
import tempfile


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def verify(path, generation, tick):
    raw = path.read_bytes()
    require(len(raw) >= 176, "short record")
    body, digest = raw[:-32], raw[-32:]
    require(hashlib.sha256(body).digest() == digest, "outer digest")
    magic, schema, gen, topology, length = struct.unpack_from("<5i", body)
    require((magic, schema, gen, topology) == (0x4F5A5334, 4, generation, 1), "schema 4 header")
    require(44 <= length <= 1_000_000 and len(body) == 20 + length + 124, "record length")
    legacy = body[20:20+length]
    require(hashlib.sha256(legacy[:-32]).digest() == legacy[-32:], "inner digest")
    require(struct.unpack_from("<6i", legacy) == (0x4F5A4F31, 3, generation, 9, 0, tick), "world header")
    require(struct.unpack_from("<i", legacy, 30*4)[0] == 80, "authoritative HP")
    words = struct.unpack_from("<31i", body, 20+length)
    require(words[4] == 80 and words[6:8] == (0, 0), "treated injuries")
    require(words[10:17] == (1, 1, 0, 0, 0, 0, 0), "conserved pack")
    return raw


def run(executable, logs):
    executable = executable.resolve(strict=True)
    require(executable.name in ("OzGame", "OzGame.exe"), "unexpected executable")
    require((executable.parent/"OzGame.pck").is_file(), "missing PCK")
    logs = logs.resolve()
    logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="oz-survival-native-") as tmp:
        root = Path(tmp)
        fixture = root/"oz-survival-play-fixture-native"
        fixture.mkdir()
        env = dict(os.environ, OZ_SURVIVAL_PLAY_FIXTURE=fixture.as_posix())
        for key, name in (("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache"),("APPDATA","appdata"),("LOCALAPPDATA","localappdata")):
            folder = root/name
            folder.mkdir()
            env[key] = str(folder)

        def launch(mode):
            log = logs/f"survival-native-{mode}.log"
            require(not log.exists(), "stale log")
            p = subprocess.run([str(executable),"--headless","--log-file",str(log),"--","--oz-outbreak","--oz-survival",f"--oz-survival-save-fixture={mode}"], cwd=executable.parent, env=env, capture_output=True, timeout=30)
            require(p.returncode == 0, f"{mode}: exit {p.returncode}, {p.stderr[-2000:]!r}")
            lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
            require("OZ_SURVIVAL_READY" in lines and f"OZ_SURVIVAL_NATIVE_PASS {mode}" in lines, f"{mode}: missing marker")
            require(not any("SCRIPT ERROR:" in x or x.startswith("ERROR:") for x in lines), f"{mode}: runtime error")
            print(f"OZ_SURVIVAL_NATIVE_PROCESS {mode}: PASS", flush=True)

        launch("write")
        first = fixture/"outbreak-00000001.ozsave"
        second = fixture/"outbreak-00000002.ozsave"
        a = verify(first, 1, 36060)
        b = verify(second, 2, 36090)
        launch("read")
        require(first.read_bytes() == a and second.read_bytes() == b, "read mutated save")
        damaged = bytearray(b)
        damaged[24] ^= 1
        second.write_bytes(damaged)
        launch("recover")
        require(first.read_bytes() == a and second.read_bytes() == damaged, "recovery mutated save")
        require({p.name for p in fixture.iterdir()} == {first.name, second.name}, "unexpected files")
    print("OZ_SURVIVAL_NATIVE_CONTRACT_PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("executable", type=Path)
    parser.add_argument("logs", type=Path)
    args = parser.parse_args()
    run(args.executable, args.logs)
