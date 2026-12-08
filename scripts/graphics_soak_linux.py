"""Bounded graphical soak of a Linux DEV export; software GL CI, not GPU acceptance."""
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile
import time

from benchmark_export_linux import sample

FRAMES = 18000
CAP = 60
MIN_SECONDS = 295
MAX_SECONDS = 420
INTERVAL = 1.0

def main():
    if len(sys.argv) != 4:
        raise SystemExit("Usage: graphics_soak_linux.py EXPORT REPORT LOG")
    exe, report, log = (Path(x).resolve() for x in sys.argv[1:])
    if not exe.is_file() or not exe.with_suffix(".pck").is_file():
        raise SystemExit("Missing native export")
    if not os.environ.get("DISPLAY"):
        raise SystemExit("Graphical display required")
    points = []
    with tempfile.TemporaryDirectory(prefix="oz-graphics-soak-") as directory:
        root = Path(directory)
        env = dict(os.environ, XDG_DATA_HOME=str(root / "data"),
                   XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"))
        start = time.monotonic()
        with log.open("wb") as stream:
            with subprocess.Popen([str(exe), "--audio-driver", "Dummy", "--resolution", "1920x1080",
                                   "--max-fps", str(CAP), "--quit-after", str(FRAMES)],
                                  cwd=exe.parent, env=env, stdin=subprocess.DEVNULL,
                                  stdout=stream, stderr=subprocess.STDOUT) as child:
                try:
                    while child.poll() is None:
                        elapsed = time.monotonic() - start
                        if elapsed > MAX_SECONDS:
                            raise TimeoutError("Graphical soak deadline")
                        point = sample(child.pid)
                        if point is not None:
                            points.append((elapsed, *point))
                        time.sleep(INTERVAL)
                    code = child.returncode
                finally:
                    if child.poll() is None:
                        child.kill()
                        child.wait()
        wall = time.monotonic() - start
    if code != 0 or not MIN_SECONDS <= wall <= MAX_SECONDS:
        raise RuntimeError(f"Invalid exit/duration: {code}, {wall:.3f}s")
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    if "OZ_CORE_READY" not in lines or not any("OpenGL API" in x for x in lines):
        raise RuntimeError("Graphical readiness not observed")
    if any("SCRIPT ERROR:" in x or x.startswith("ERROR:") for x in lines):
        raise RuntimeError("Runtime error in soak log")
    first = [x[2] for x in points if 30 <= x[0] < 90]
    last = [x[2] for x in points if wall - 70 <= x[0] < wall - 10]
    if len(points) < 250 or len(first) < 40 or len(last) < 40:
        raise RuntimeError("Insufficient samples")
    initial = statistics.median(first)
    final = statistics.median(last)
    result = {
        "schema": 1, "scope": "Linux software GL virtual display, stationary Foundation; game process only",
        "revision": os.environ.get("GITHUB_SHA"), "frames_requested": FRAMES,
        "fps_cap": CAP, "requested_window": [1920, 1080], "audio": "Dummy",
        "wall_seconds": round(wall, 3), "exit_code": code,
        "sample_interval_seconds": INTERVAL, "samples": len(points),
        "sampled_peak_rss_bytes": max(x[2] for x in points),
        "early_median_rss_bytes": initial, "late_median_rss_bytes": final,
        "median_rss_delta_bytes": final - initial,
        "sampled_cpu_seconds": points[-1][1],
        "sampled_mean_cpu_percent_one_core": round(100 * points[-1][1] / max(points[-1][0], 0.001), 2),
        "ready": True
    }
    report.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("OZ_GRAPHICS_SOAK_PASS", json.dumps(result, sort_keys=True))

if __name__ == "__main__":
    main()
