extends RefCounted
## Bounded, authoritative entity registry for the DEV neighborhood.
## Scene instances are not owners. Active IDs are a derived view, never a second registry.
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Infection = preload("res://outbreak/infection_state.gd")
enum State { ROUTINE, FLEE, TRANSFORMED, DEAD }
const MAX_ENTITIES: int = 256
const MAX_ACTIVE: int = 32

var _records: Dictionary = {}
var _next_id: int = 1
var _configured: bool = false
var _durations: Array = []
var _chance: int = 0
var _seed: int = 1
var _center := Vector2i.ZERO
var _has_center: bool = false

func configure(durations: Array, chance: Variant, seed: Variant) -> bool:
	if _configured:
		return false
	var probe = Infection.new()
	if not probe.configure(durations, chance, seed):
		return false
	_durations = durations.duplicate()
	_chance = int(chance)
	_seed = int(seed)
	_configured = true
	return true

func _valid_location(chunk: Vector2i, floor: int) -> bool:
	return Terrain.valid_chunk(chunk) and (floor == 0 or (floor == 1 and not Layout.descriptor(chunk).is_empty()))

func spawn(chunk: Vector2i, floor: int = 0) -> int:
	if not _configured or _records.size() >= MAX_ENTITIES or not _valid_location(chunk, floor):
		return 0
	var id: int = _next_id
	var infection = Infection.new()
	var seed: int = (_seed - 1 + id - 1) % (Infection.RNG_MODULUS - 1) + 1
	if not infection.configure(_durations, _chance, seed):
		return 0
	_records[id] = {"chunk": chunk, "floor": floor, "state": State.ROUTINE, "infection": infection}
	_next_id += 1
	return id

func count() -> int:
	return _records.size()

func entity(id: int) -> Dictionary:
	if not _records.has(id):
		return {}
	var r: Dictionary = _records[id]
	return {"id": id, "chunk": r["chunk"], "floor": r["floor"], "state": r["state"],
		"infection": r["infection"].snapshot()}

func sync_active(center: Vector2i) -> bool:
	if not Terrain.valid_chunk(center):
		return false
	_center = center
	_has_center = true
	return true

func active_ids() -> Array[int]:
	var result: Array[int] = []
	if not _has_center:
		return result
	var wanted := Terrain.wanted_chunks(_center)
	var ids: Array = _records.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = _records[id]
		if r["state"] != State.DEAD and wanted.has(r["chunk"]):
			result.append(int(id))
			if result.size() == MAX_ACTIVE:
				break
	return result

func set_threat(id: int, threatened: bool) -> bool:
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] != State.ROUTINE and r["state"] != State.FLEE:
		return false
	r["state"] = State.FLEE if threatened else State.ROUTINE
	return true

func relocate(id: int, chunk: Vector2i) -> bool:
	# Logical ground-chunk handoff only. Navigation/physical validation belongs to later integration.
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	var origin: Vector2i = r["chunk"]
	if r["state"] == State.DEAD or not _valid_location(chunk, int(r["floor"])):
		return false
	if chunk == origin:
		return true
	if r["floor"] != 0 or absi(chunk.x - origin.x) + absi(chunk.y - origin.y) != 1:
		return false
	r["chunk"] = chunk
	return true

func expose(id: int) -> bool:
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] == State.DEAD or r["state"] == State.TRANSFORMED:
		return false
	return r["infection"].expose()

func mark_dead(id: int) -> bool:
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] == State.DEAD:
		return false
	r["state"] = State.DEAD
	return true

func advance_ticks(ticks: Variant = 1) -> bool:
	if not _configured or typeof(ticks) != TYPE_INT or ticks < 0 or ticks > Infection.MAX_BATCH:
		return false
	# All records are configured on insertion. Offscreen records retain infection time.
	# No per-tick loop: bounded by MAX_ENTITIES and O01's bounded transitions.
	for id in _records:
		var r: Dictionary = _records[id]
		if r["state"] == State.DEAD or r["state"] == State.TRANSFORMED:
			continue
		r["infection"].advance_ticks(ticks)
		if r["infection"].stage() == Infection.Stage.TRANSFORMED:
			r["state"] = State.TRANSFORMED
	return true
