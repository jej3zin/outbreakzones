extends "res://performance/frame_probe.gd"
## Opt-in synthetic streaming traversal. No files, input replay or production save writes.
const Route = preload("res://performance/world_route.gd")
const Terrain = preload("res://world/terrain.gd")
const EVERY_FRAMES: int = 25
var _route: Array[Vector2] = Route.positions()
var _route_index: int = 0
var _sync_ms: Array[float] = []
var _peak_chunks: int = 0
var _peak_buildings: int = 0

func _ready() -> void:
	scenario = "world_streaming"
	super._ready()

func _process(delta: float) -> void:
	if not _finished and _warmup_left == 0 and _route_index < _route.size() and _samples.size() >= _route_index * EVERY_FRAMES:
		var world: Node2D = get_parent()
		var state: Dictionary = world.snapshot_state()
		state["position"] = _route[_route_index]
		var started := Time.get_ticks_usec()
		if not world.restore_state(state):
			push_error("World probe relocation failed")
			_finished = true
			get_tree().quit(2)
			return
		_sync_ms.append(float(Time.get_ticks_usec() - started) / 1000.0)
		_route_index += 1
		var chunks: int = world.get_node("Terrain").active_count()
		var buildings: int = world.get_node("Buildings").active_count()
		_peak_chunks = maxi(_peak_chunks, chunks)
		_peak_buildings = maxi(_peak_buildings, buildings)
		if chunks > Terrain.MAX_ACTIVE or buildings > Terrain.MAX_ACTIVE:
			push_error("World probe active region bound exceeded")
			_finished = true
			get_tree().quit(2)
			return
	super._process(delta)

func _report() -> void:
	if _route_index != _route.size():
		push_error("World probe incomplete route")
		return
	_sync_ms.sort()
	print("OZ_WORLD_STREAM_BASELINE ", JSON.stringify({
		"schema": 1, "scenario": "synthetic_chunk_relocation",
		"regions": _route_index, "peak_chunks": _peak_chunks, "peak_buildings": _peak_buildings,
		"sync_p50_ms": percentile(_sync_ms, 0.50), "sync_p95_ms": percentile(_sync_ms, 0.95),
		"sync_max_ms": _sync_ms[-1]
	}))
	super._report()
