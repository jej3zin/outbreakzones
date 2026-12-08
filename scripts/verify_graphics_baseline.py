"""Parse graphical benchmark evidence; validate measurement contract, not hardware targets."""
import json
import math
from pathlib import Path
import sys

log, output = map(Path, sys.argv[1:3])
lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
if "OZ_CORE_READY" not in lines or any("SCRIPT ERROR:" in x or x.startswith("ERROR:") for x in lines):
    raise SystemExit("Runtime readiness/error gate failed")
prefix = "OZ_GRAPHICS_BASELINE "
reports = [json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
if len(reports) != 1:
    raise SystemExit("Expected exactly one graphical benchmark report")
r = reports[0]
if r["schema"] != 1 or r["samples"] != 1800 or r["warmup_intervals"] != 120 or r["display"].lower() == "headless":
    raise SystemExit("Invalid sample contract")
if r["scenario"] != "foundation_idle" or r["renderer"] != "gl_compatibility":
    raise SystemExit("Unexpected scenario or renderer")
if (r["window_width"], r["window_height"]) != (1920, 1080):
    raise SystemExit("Not the required FHD window")
if not r["adapter"]:
    raise SystemExit("No graphics adapter reported")
for key in ("duration_seconds", "mean_fps", "p50_ms", "p95_ms", "p99_ms", "max_ms", "one_percent_low_fps"):
    if not isinstance(r[key], (int, float)) or not math.isfinite(r[key]) or r[key] <= 0:
        raise SystemExit(f"Invalid metric: {key}")
if not r["p50_ms"] <= r["p95_ms"] <= r["p99_ms"] <= r["max_ms"]:
    raise SystemExit("Invalid percentile order")
if not 0 <= r["stalls_ge_100ms"] <= r["samples"]:
    raise SystemExit("Invalid stall count")
if not math.isclose(r["mean_fps"], r["samples"] / r["duration_seconds"], rel_tol=0.001):
    raise SystemExit("Inconsistent FPS")
output.write_text(json.dumps(r, indent=2) + "\n", encoding="utf-8")
print("OZ_GRAPHICS_CONTRACT_PASS")
