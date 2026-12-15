"""Independent Godot source processes, isolated synthetic checkpoint fixture."""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import time


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def verify_record(path, generation, schema, tick, memory=None):
    raw = path.read_bytes()
    body, checksum = raw[:-32], raw[-32:]
    require(len(body) % 4 == 0 and hashlib.sha256(body).digest() == checksum,
            f"{path.name}: invalid digest or size")
    words = struct.unpack(f"<{len(body)//4}i", body)
    require(words[:7] == (0x4F5A4F31, schema, generation, 2, 0, tick, 0),
            f"{path.name}: header mismatch")
    base = 25 + 2 * 10 + 64 * 3
    require(len(words) == base + (12 if schema == 2 else 0), "layout mismatch")
    if schema == 2:
        require(words[base:base+5] == (80, 100, 5, 5, 1), "AI policy/count")
        require(words[base+5:] == (1, 5, 1, 35, 32, 0, memory), "AI memory mismatch")
        require(words[25+10+4] == 3 and words[25+10+5] == 0, "dead entity not persisted")
    return raw


def run(engine, project, logs):
    project = project.resolve(strict=True)
    logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="oz-outbreak-process-") as temp:
        root = Path(temp)
        fixture = root / "oz-outbreak-process-fixture-ci"
        fixture.mkdir()
        env = dict(os.environ, OZ_OUTBREAK_PROCESS_FIXTURE=fixture.as_posix())
        for key, name in (("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"),
                          ("XDG_CACHE_HOME", "cache"), ("APPDATA", "appdata"),
                          ("LOCALAPPDATA", "localappdata")):
            folder = root / name
            folder.mkdir()
            env[key] = str(folder)

        def command(mode):
            return [engine, "--headless", "--path", str(project), "--script",
                    "res://tests/outbreak_process_probe.gd", "--", mode]

        def check_log(mode, code, output):
            log = logs / f"outbreak-process-{mode}.log"
            require(not log.exists(), "refusing stale evidence")
            log.write_text(output, encoding="utf-8")
            require(code == 0, f"{mode}: exit {code}: {output[-2000:]}")
            require(f"OZ_OUTBREAK_PROCESS_PASS {mode}" in output.splitlines(), f"{mode}: marker absent")
            require(not any("SCRIPT ERROR:" in s or s.startswith("ERROR:") for s in output.splitlines()),
                    f"{mode}: runtime error")
            print(f"OUTBREAK_PROCESS {mode}: PASS", flush=True)

        def launch(mode):
            result = subprocess.run(command(mode), env=env, capture_output=True,
                                    text=True, encoding="utf-8", errors="replace", timeout=30)
            check_log(mode, result.returncode, result.stdout + result.stderr)

        launch("write")
        files = [fixture / f"outbreak-{i:08d}.ozsave" for i in range(1, 5)]
        first = verify_record(files[0], 1, 1, 4)
        second = verify_record(files[1], 2, 2, 6, 3)
        third = verify_record(files[2], 3, 2, 7, 2)
        staging = fixture / "outbreak-00000004.ozsave.tmp-interrupted"
        staging.write_bytes(b"interrupted synthetic write")
        world = fixture / "gen-00000001.ozsave"
        world.write_bytes(b"untouched World fixture")
        guard = fixture / "outbreak-writer.pending"
        owner = subprocess.Popen(command("hold"), env=env, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        try:
            deadline = time.monotonic() + 8
            while not (root / "owner-ready").exists() and owner.poll() is None and time.monotonic() < deadline:
                time.sleep(0.025)
            require((root / "owner-ready").is_file() and guard.is_dir() and owner.poll() is None,
                    "independent writer failed to acquire guard")
            launch("blocked")
            require(owner.poll() is None and guard.is_dir(), "contender disturbed live owner")
            require([p.read_bytes() for p in files[:3]] == [first, second, third] and not files[3].exists(),
                    "contender modified generations")
            (root / "owner-release").write_text("release", encoding="utf-8")
            output, _ = owner.communicate(timeout=10)
            check_log("hold", owner.returncode, output)
            require(not guard.exists(), "owner failed to release guard")
        finally:
            if owner.poll() is None:
                owner.kill()
                owner.communicate(timeout=5)
        launch("read")
        require([p.read_bytes() for p in files[:3]] == [first, second, third], "read changed bytes")
        damaged = bytearray(third)
        damaged[24] ^= 1
        files[2].write_bytes(damaged)
        launch("recover")
        fourth = verify_record(files[3], 4, 2, 7, 2)
        require(fourth[12:-32] == third[12:-32], "continued state differs")
        require([p.read_bytes() for p in files[:3]] == [first, second, damaged], "recovery changed originals")
        require(staging.read_bytes() == b"interrupted synthetic write" and world.read_bytes() == b"untouched World fixture",
                "staging or World modified")
        future = bytearray(fourth[:-32])
        struct.pack_into("<ii", future, 4, 99, 5)
        future += hashlib.sha256(future).digest()
        future_path = fixture / "outbreak-00000005.ozsave"
        future_path.write_bytes(future)
        launch("future")
        require(future_path.read_bytes() == future and not (fixture / "outbreak-00000006.ozsave").exists(),
                "future schema overwritten")
        require(not guard.exists(), "writer guard retained unexpectedly")
    print("OZ_OUTBREAK_MULTIPROCESS_PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("engine")
    parser.add_argument("project", type=Path)
    parser.add_argument("logs", type=Path)
    args = parser.parse_args()
    run(args.engine, args.project, args.logs)
