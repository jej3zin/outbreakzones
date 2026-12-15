"""Native Outbreak export: isolated schema 3 process recovery."""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import subprocess
import tempfile

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def verify_record(path, generation, upper):
    raw = path.read_bytes()
    body, digest = raw[:-32], raw[-32:]
    require(len(body) == (25 + 9*10 + 64*3 + 5 + 4)*4, "schema 3 length")
    require(hashlib.sha256(body).digest() == digest, "schema 3 digest")
    words = struct.unpack(f"<{len(body)//4}i", body)
    require(words[:10] == (0x4F5A4F31,3,generation,9,0,36006 if upper else 36000,0,0,0,1), "header")
    require(words[25:32] == ((1,260,229,1,0,70,12) if upper else (1,16,16,0,0,100,0)), "player record")
    require(words[-9:-4] == (120,120,12,120,0), "AI policy")
    require(struct.unpack("<iffi",body[-16:]) == ((1,260.25,228.5,3) if upper else (1,16.0,16.0,1)), "player view")
    return raw

def run(executable, logs):
    executable = executable.resolve(strict=True)
    require(executable.name in ("OzGame","OzGame.exe"),"unexpected executable")
    require((executable.parent/"OzGame.pck").is_file(),"missing PCK")
    logs = logs.resolve()
    logs.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="oz-native-outbreak-") as tmp:
        root = Path(tmp)
        fixture = root/"oz-outbreak-play-fixture-native"
        fixture.mkdir()
        env = dict(os.environ,OZ_OUTBREAK_PLAY_FIXTURE=fixture.as_posix())
        for key,name in (("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache"),("APPDATA","appdata"),("LOCALAPPDATA","localappdata")):
            folder = root/name
            folder.mkdir()
            env[key] = str(folder)
        def launch(mode):
            log = logs/f"outbreak-native-play-{mode}.log"
            require(not log.exists(),"stale log")
            p = subprocess.run([str(executable),"--headless","--log-file",str(log),"--","--oz-outbreak",f"--oz-outbreak-save-fixture={mode}"],cwd=executable.parent,env=env,capture_output=True,timeout=30)
            require(p.returncode == 0,f"{mode}: exit {p.returncode}, {p.stderr[-2000:]!r}")
            lines = log.read_text(encoding="utf-8",errors="replace").splitlines()
            require(f"OZ_NATIVE_PLAY_PASS {mode}" in lines and "OZ_OUTBREAK_READY" in lines,f"{mode}: missing marker")
            require(not any("SCRIPT ERROR:" in x or x.startswith("ERROR:") for x in lines),f"{mode}: runtime error")
            print(f"OZ_NATIVE_PLAY_PROCESS {mode}: PASS",flush=True)
        launch("write")
        first,second,third = [fixture/f"outbreak-{i:08d}.ozsave" for i in (1,2,3)]
        original = verify_record(first,1,False)
        newer = verify_record(second,2,True)
        staging = fixture/"outbreak-00000003.ozsave.tmp-interrupted"
        staging.write_bytes(b"interrupted fixture")
        world = fixture/"gen-00000001.ozsave"
        world.write_bytes(b"World fixture untouched")
        guard = fixture/"outbreak-writer.pending"
        guard.mkdir()
        launch("blocked")
        require(guard.is_dir() and not third.exists(),"writer guard broken")
        require(first.read_bytes()==original and second.read_bytes()==newer,"blocked changed data")
        guard.rmdir()
        launch("read")
        require(first.read_bytes()==original and second.read_bytes()==newer,"read changed data")
        damaged = bytearray(newer)
        damaged[24] ^= 1
        second.write_bytes(damaged)
        launch("recover")
        recovered = verify_record(third,3,False)
        require(recovered[12:-32]==original[12:-32],"recovery differs")
        require(first.read_bytes()==original and second.read_bytes()==damaged,"original modified")
        require(staging.read_bytes()==b"interrupted fixture" and world.read_bytes()==b"World fixture untouched","unrelated file modified")
        require(not guard.exists() and len(list(fixture.iterdir()))==5,"unexpected files")
    print("OZ_NATIVE_PLAY_CONTRACT_PASS")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("executable",type=Path)
    parser.add_argument("logs",type=Path)
    args = parser.parse_args()
    run(args.executable,args.logs)
