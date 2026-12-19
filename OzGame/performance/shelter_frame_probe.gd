extends "res://performance/frame_probe.gd"
## Synthetic opt-in workload, never a normal gameplay save.
const Placement = preload("res://shelter/placement.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Clock = preload("res://core/world_clock.gd")
const STRUCTURES: int = 24
var _initial_tick: int = -1
var _last_tick: int = -1
var _peak_active: int = 0

static func _walk_to(world: Node2D, target: Vector2i) -> bool:
	var actors: RefCounted = world.simulation().registry
	var body: CharacterBody2D = world.get_node("Actors/Player")
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target-pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
		body.position = Vector2(pixel)
	return false

static func prepare(world: Node2D) -> bool:
	var site: RefCounted = world.get("_shelter")
	var survival: RefCounted = world.get("_survival")
	if site == null or survival == null or site.structure_count() != 0:
		return false
	if not _walk_to(world,Vector2i(64,16)) or not _walk_to(world,Vector2i(64,80)) or not _walk_to(world,Vector2i(336,80)):
		return false
	var rows: Dictionary = {}
	for y in range(3,11):
		for x in range(10,14):
			var cell := Vector3i(x,y,0)
			if not Placement.allowed_cell(cell):
				continue
			var index: int = rows.size()
			var kind: String = ["barricade","wall","gate"][index%3]
			rows[cell] = {"kind":kind,"hp":[100,200,150][index%3],"open":kind == "gate" and index%2 == 0}
			if rows.size() == STRUCTURES:
				break
		if rows.size() == STRUCTURES:
			break
	if rows.size() != STRUCTURES or not site.restore_structures(rows,survival.snapshot()["supplies"]):
		return false
	world.get_node("Actors/Player").set_physics_process(false)
	world._refresh_shelter_projection()
	world._refresh_preview()
	return world.get_node("ShelterStructures").visible_count() == STRUCTURES

func _ready() -> void:
	scenario = "shelter_24_structures"
	super._ready()

func _process(delta: float) -> void:
	if _finished:
		return
	var world = get_parent()
	var sim = world.simulation()
	var site: RefCounted = world.get("_shelter")
	var projection: Node2D = world.get_node("ShelterStructures")
	if world.player_dead() or site.structure_count() != STRUCTURES or projection.visible_count() != STRUCTURES:
		_finished = true
		push_error("OZ_SHELTER_GRAPHICS workload interrupted")
		get_tree().quit(2)
		return
	_peak_active = maxi(_peak_active,sim.registry.active_ids().size())
	if _warmup_left == 0:
		_last_tick = sim.clock.day_index()*Clock.TICKS_PER_DAY+sim.clock.tick_of_day()
		if _initial_tick < 0:
			_initial_tick = _last_tick
	# At the reporting boundary fail rather than printing a false successful run.
	if _samples.size() == SAMPLE_COUNT-1 and (_last_tick <= _initial_tick or _peak_active <= 1 or _peak_active > Registry.MAX_ACTIVE):
		_finished = true
		push_error("OZ_SHELTER_GRAPHICS incomplete simulation workload")
		get_tree().quit(2)
		return
	super._process(delta)

func _report() -> void:
	print("OZ_SHELTER_GRAPHICS_LOAD ",JSON.stringify({"schema":1,"structures":STRUCTURES,"peak_active":_peak_active,"sample_ticks":_last_tick-_initial_tick}))
	super._report()
