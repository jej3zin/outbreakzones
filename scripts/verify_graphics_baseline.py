"""Parse graphical benchmark evidence; validate measurement contract, not hardware targets."""
import json
import math
from pathlib import Path
import sys

log, output = map(Path, sys.argv[1:3])
lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
scenario = sys.argv[3] if len(sys.argv) == 4 else "foundation_idle"
if scenario not in ("foundation_idle", "world_streaming", "outbreak_population_256"):
    raise SystemExit("Unsupported scenario")
ready = {"world_streaming": "OZ_WORLD_READY", "foundation_idle": "OZ_CORE_READY", "outbreak_population_256": "OZ_OUTBREAK_READY"}[scenario]
if ready not in lines or any("SCRIPT ERROR:" in x or x.startswith("ERROR:") for x in lines):
    raise SystemExit("Runtime readiness/error gate failed")
prefix = "OZ_GRAPHICS_BASELINE "
reports = [json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
if len(reports) != 1:
    raise SystemExit("Expected exactly one graphical benchmark report")
r = reports[0]
if r["schema"] != 1 or r["samples"] != 1800 or r["warmup_intervals"] != 120 or r["display"].lower() == "headless":
    raise SystemExit("Invalid sample contract")
if r["scenario"] != scenario or r["renderer"] != "gl_compatibility":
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
if scenario == "world_streaming":
    stream_prefix = "OZ_WORLD_STREAM_BASELINE "
    streams = [json.loads(x[len(stream_prefix):]) for x in lines if x.startswith(stream_prefix)]
    if len(streams) != 1:
        raise SystemExit("Expected one World streaming report")
    stream = streams[0]
    if stream["schema"] != 1 or stream["regions"] != 64 or stream["scenario"] != "synthetic_chunk_relocation":
        raise SystemExit("Incomplete World streaming route")
    if not 1 <= stream["peak_chunks"] <= 25 or not 1 <= stream["peak_buildings"] <= 25:
        raise SystemExit("Invalid active-region bounds")
    times = [stream[key] for key in ("sync_p50_ms", "sync_p95_ms", "sync_max_ms")]
    if not all(isinstance(x, (int,float)) and math.isfinite(x) and x >= 0 for x in times) or times != sorted(times):
        raise SystemExit("Invalid streaming timings")
    r["streaming"] = stream
if scenario == "outbreak_population_256":
    load_prefix = "OZ_OUTBREAK_GRAPHICS_LOAD "
    loads = [json.loads(x[len(load_prefix):]) for x in lines if x.startswith(load_prefix)]
    if len(loads) != 1:
        raise SystemExit("Expected one Outbreak population report")
    load = loads[0]
    if load["schema"] != 1 or load["records"] != 256 or load["peak_active"] != 32 or load["peak_markers"] != 31 or load["sample_ticks"] <= 0:
        raise SystemExit("Invalid Outbreak workload")
    if (r["viewport_width"], r["viewport_height"]) != (640, 360) or r["max_fps"] != 60:
        raise SystemExit("Invalid Outbreak viewport or FPS cap")
    r["population"] = load
output.write_text(json.dumps(r, indent=2) + "\n", encoding="utf-8")
print("OZ_GRAPHICS_CONTRACT_PASS")
