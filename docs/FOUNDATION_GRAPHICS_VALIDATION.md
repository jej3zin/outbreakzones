# Foundation RC1 — graphical validation

Based on validated test-only increment efa198f12887ef17beccf17dc9f6342efc03ea78. Adds opt-in instrumentation only when explicit user argument --oz-perf is supplied. Ordinary gameplay unchanged; no new assets, dependencies, network, persistent data or telemetry. Benchmark exits automatically after 120 warmup intervals and 1800 measured main-loop intervals, or fails after 120 seconds. Headless invocation rejected. Reports mean FPS, nearest-rank p50/p95/p99, maximum, 1% low (reciprocal of mean of slowest 1% of intervals), stalls >=100ms, renderer, adapter, window/viewport sizes, FPS cap and VSync. Main-loop intervals are not display presentation timestamps or GPU execution times.

CI runs the actual Linux export under Xvfb and software GL at 1920x1080, cap 60 FPS, isolated data directory, stationary arena without synthetic input. Checks readiness, runtime errors, sample count, resolution, renderer and metric consistency; uploads raw log and JSON. No hard performance threshold on virtualized software renderer. Prior 140 headless cycles are separate evidence, not graphical results. Local hardware comparison requires three repeats with same settings, idle scene, real GPU and no concurrent stress. Windows graphical runtime and actual GPU/VRAM, long-run leak checks, input/UI interactions remain pending. 60 FPS FHD target and provisional p95 <=16.67 ms not proven. No game art change. Future scenarios add representative entities/world, not merely empty arena. No merge or release.

Local DEV command after new export is validated:
```bash
./OzGame --resolution 1920x1080 --max-fps 60 -- --oz-perf
```
Run from extracted folder (not overwrite old install), keep window focused and idle. Output contains one OZ_GRAPHICS_BASELINE line. Do not run on actual play session. First validate package checksums. On Windows use OzGame.exe and capture stdout if available.
