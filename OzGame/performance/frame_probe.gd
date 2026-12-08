extends Node
## Explicitly opt-in DEV benchmark; no sampling during ordinary gameplay.
const WARMUP: int = 120
const SAMPLE_COUNT: int = 1800
const LIMIT_USEC: int = 120000000
var scenario: String = "foundation_idle"
var _started: int = 0
var _previous: int = 0
var _warmup_left: int = WARMUP
var _samples: Array[float] = []
var _finished: bool = false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("OZ_PERF requires graphical display")
		_finished = true
		get_tree().quit(2)
		return
	_started = Time.get_ticks_usec()
	_previous = _started

static func percentile(sorted: Array[float], fraction: float) -> float:
	var index := clampi(ceili(fraction * sorted.size()) - 1, 0, sorted.size() - 1)
	return sorted[index]

func _process(_delta: float) -> void:
	if _finished:
		return
	var now := Time.get_ticks_usec()
	if now - _started > LIMIT_USEC:
		_finished = true
		push_error("OZ_PERF timed out")
		get_tree().quit(2)
		return
	var interval := now - _previous
	_previous = now
	if _warmup_left > 0:
		_warmup_left -= 1
		return
	if interval <= 0:
		return
	_samples.append(float(interval) / 1000.0)
	if _samples.size() == SAMPLE_COUNT:
		_finished = true
		_report()
		get_tree().quit(0)

func _report() -> void:
	var total: float = 0.0
	var stalls: int = 0
	for value in _samples:
		total += value
		if value >= 100.0:
			stalls += 1
	_samples.sort()
	var slow_count: int = maxi(1, ceili(SAMPLE_COUNT * 0.01))
	var slow_total: float = 0.0
	for index in range(SAMPLE_COUNT - slow_count, SAMPLE_COUNT):
		slow_total += _samples[index]
	var size := DisplayServer.window_get_size()
	var viewport_size := get_viewport().get_visible_rect().size
	var report := {
		"schema": 1,
		"scope": "graphical main-loop frame intervals; not GPU execution time",
		"scenario": scenario,
		"engine": Engine.get_version_info()["string"],
		"display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"window_width": size.x,
		"window_height": size.y,
		"viewport_width": viewport_size.x,
		"viewport_height": viewport_size.y,
		"max_fps": Engine.max_fps,
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"warmup_intervals": WARMUP,
		"samples": SAMPLE_COUNT,
		"duration_seconds": total / 1000.0,
		"mean_fps": 1000.0 * SAMPLE_COUNT / total,
		"p50_ms": percentile(_samples, 0.50),
		"p95_ms": percentile(_samples, 0.95),
		"p99_ms": percentile(_samples, 0.99),
		"max_ms": _samples[-1],
		"one_percent_low_fps": 1000.0 * slow_count / slow_total,
		"stalls_ge_100ms": stalls
	}
	print("OZ_GRAPHICS_BASELINE ", JSON.stringify(report))
