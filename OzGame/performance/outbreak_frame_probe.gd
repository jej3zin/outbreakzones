extends "res://performance/frame_probe.gd"
## Graphical measurement of the actual opt-in Outbreak scene.
const Registry = preload("res://outbreak/civilian_registry.gd")
var _peak_active: int = 0
var _peak_markers: int = 0
var _start_tick: int = -1
var _last_tick: int = -1

func _ready() -> void:
	scenario = "outbreak_population_256"
	super._ready()

func _process(delta: float) -> void:
	if _finished:
		return
	var world = get_parent()
	var sim = world.simulation()
	if world.player_dead() or sim.registry.count() != 256:
		_finished = true
		push_error("Outbreak graphical workload interrupted")
		get_tree().quit(2)
		return
	var active: int = sim.registry.active_ids().size()
	var markers: int = world.marker_count()
	_peak_active = maxi(_peak_active,active)
	_peak_markers = maxi(_peak_markers,markers)
	if active > Registry.MAX_ACTIVE or markers > Registry.MAX_ACTIVE - 1:
		_finished = true
		push_error("Outbreak graphical population bound exceeded")
		get_tree().quit(2)
		return
	if _warmup_left == 0:
		_last_tick = sim.clock.tick_of_day()
		if _start_tick == -1:
			_start_tick = _last_tick
	super._process(delta)

func _report() -> void:
	if _peak_active != Registry.MAX_ACTIVE or _last_tick <= _start_tick:
		push_error("Outbreak graphical workload incomplete")
		return
	print("OZ_OUTBREAK_GRAPHICS_LOAD ",JSON.stringify({"schema":1,"records":256,"peak_active":_peak_active,
		"peak_markers":_peak_markers,"sample_ticks":_last_tick-_start_tick}))
	super._report()
