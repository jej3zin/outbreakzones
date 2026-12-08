"""Measure an isolated native Linux export; not a graphics or hardware benchmark."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

def sample(pid):
    try:
        fields = (Path("/proc") / str(pid) / "stat").read_text().rsplit(")", 1)[1].split()
        cpu = (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK")
        rss = int(fields[21]) * os.sysconf("SC_PAGE_SIZE")
        return cpu, rss
    except (FileNotFoundError, ProcessLookupError):
        return None

def main():
    folder = Path(sys.argv[1]).resolve()
    output = Path(sys.argv[2])
    exe = folder / "OzGame"
    exe.chmod(0o700)
    with tempfile.TemporaryDirectory(prefix="oz-headless-") as directory:
        root = Path(directory)
        env = dict(os.environ, XDG_DATA_HOME=str(root / "data"), XDG_CONFIG_HOME=str(root / "config"),
                   XDG_CACHE_HOME=str(root / "cache"))
        log = root / "game.log"
        samples = []
        start = time.monotonic()
        with log.open("wb") as stream:
            with subprocess.Popen([str(exe), "--headless", "--max-fps", "60", "--quit-after", "1800"],
                                  cwd=folder, env=env, stdin=subprocess.DEVNULL,
                                  stdout=stream, stderr=subprocess.STDOUT) as child:
                try:
                    while child.poll() is None:
                        elapsed = time.monotonic() - start
                        if elapsed > 75:
                            raise TimeoutError("Headless benchmark exceeded 75 seconds")
                        point = sample(child.pid)
                        if point is not None:
                            samples.append((elapsed, *point))
                        time.sleep(0.25)
                    if child.returncode != 0:
                        raise RuntimeError(f"Export exit code: {child.returncode}")
                finally:
                    if child.poll() is None:
                        child.kill()
                        child.wait()
        wall = time.monotonic() - start
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        if "OZ_CORE_READY" not in lines or any("SCRIPT ERROR:" in line or line.startswith("ERROR:") for line in lines):
            raise RuntimeError("Export readiness or runtime error")
        if len(samples) < 10:
            raise RuntimeError("Insufficient benchmark samples")
        last = samples[-1]
        report = {"schema": 1, "scope": "Linux CI native game headless, no launcher/UI/GPU benchmark",
                  "revision": os.environ.get("GITHUB_SHA"), "frames_requested": 1800,
                  "wall_seconds": round(wall, 3), "samples": len(samples),
                  "sample_interval_seconds": 0.25,
                  "sampled_peak_rss_bytes": max(s[2] for s in samples),
                  "sampled_cpu_seconds": last[1],
                  "sampled_mean_cpu_percent_one_core": round(100 * last[1] / max(last[0], 0.001), 2),
                  "exit_code": 0, "ready": True}
        output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print("OZ_HEADLESS_BASELINE", json.dumps(report, sort_keys=True))

if __name__ == "__main__":
    main()
