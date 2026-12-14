extends RefCounted
## W05 DEV: one immutable, self-contained binary snapshot per generation.
## Cooperative DEV writers serialize publication with an exclusive directory.
## No object deserialization, no automatic deletion of saves or stale locks.
const Clock = preload("res://core/world_clock.gd")
const Terrain = preload("res://world/terrain.gd")
const Calendar = preload("res://world/calendar.gd")
const Layout = preload("res://world/building_layout.gd")
const MAGIC: int = 0x4f5a5331
const SCHEMA: int = 1
const UPPER_SCHEMA: int = 2
const BODY_SIZE: int = 48
const RECORD_SIZE: int = 80
const MAX_GENERATIONS: int = 128
const MAX_GENERATION: int = 99999999
const WRITE_LOCK: String = "writer.pending"
var _directory: String

func _init(directory: String) -> void:
	_directory = ProjectSettings.globalize_path(directory)

static func valid_position(pixel: Vector2) -> bool:
	if not pixel.is_finite():
		return false
	var low: float = Terrain.MIN_PIXEL + 8
	var high: float = Terrain.MAX_PIXEL - 8
	if pixel.x < low or pixel.y < low or pixel.x > high or pixel.y > high:
		return false
	var descriptor := Layout.descriptor(Terrain.chunk_at(pixel))
	if not descriptor.is_empty():
		var local := pixel - Vector2(descriptor["origin"])
		for wall in Layout.wall_rects():
			if wall.grow(7.9).has_point(local):
				return false
	return true

static func valid_state(state: Dictionary) -> bool:
	if state.get("seed") != Terrain.SEED:
		return false
	if state.size() != (5 if state.has("floor") else 4):
		return false
	if state.has("floor") and (typeof(state["floor"]) != TYPE_INT or state["floor"] != 1):
		return false
	if typeof(state.get("position")) != TYPE_VECTOR2 or not valid_position(state["position"]):
		return false
	if state.has("floor"):
		var descriptor := Layout.descriptor(Terrain.chunk_at(state["position"]))
		if descriptor.is_empty() or not Layout.upper_position_valid(state["position"] - Vector2(descriptor["origin"])):
			return false
	var zoom: Variant = state.get("zoom")
	if typeof(zoom) != TYPE_INT or zoom < 1 or zoom > 3:
		return false
	if typeof(state.get("clock")) != TYPE_DICTIONARY:
		return false
	var clock := Clock.new()
	return clock.restore(state["clock"])

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > MAX_GENERATION or not valid_state(state):
		return PackedByteArray()
	var body := PackedByteArray()
	body.resize(BODY_SIZE)
	var pixel: Vector2 = state["position"]
	var clock: Dictionary = state["clock"]
	body.encode_u32(0, MAGIC)
	body.encode_u32(4, UPPER_SCHEMA if state.has("floor") else SCHEMA)
	body.encode_u32(8, generation)
	body.encode_u32(12, state["seed"])
	body.encode_u32(16, clock["day_index"])
	body.encode_u32(20, clock["tick_of_day"])
	body.encode_double(24, pixel.x)
	body.encode_double(32, pixel.y)
	body.encode_u32(40, state["zoom"])
	body.encode_u32(44, Calendar.VERSION)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(body)
	body.append_array(hash.finish())
	return body

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if record.size() != RECORD_SIZE:
		return {"status": "corrupt"}
	var body := record.slice(0, BODY_SIZE)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(body)
	if hash.finish() != record.slice(BODY_SIZE):
		return {"status": "corrupt"}
	if body.decode_u32(0) != MAGIC or body.decode_u32(8) != generation:
		return {"status": "corrupt"}
	var schema := body.decode_u32(4)
	if (schema != SCHEMA and schema != UPPER_SCHEMA) or body.decode_u32(44) != Calendar.VERSION:
		return {"status": "incompatible"}
	var state := {"seed": body.decode_u32(12),
		"clock": {"schema": 1, "day_index": body.decode_u32(16), "tick_of_day": body.decode_u32(20)},
		"position": Vector2(body.decode_double(24), body.decode_double(32)),
		"zoom": body.decode_u32(40)}
	if schema == UPPER_SCHEMA:
		state["floor"] = 1
	if state["seed"] != Terrain.SEED:
		return {"status": "incompatible"}
	if not valid_state(state):
		return {"status": "corrupt"}
	return {"status": "ok", "generation": generation, "state": state}

func _filename(generation: int) -> String:
	return "gen-%08d.ozsave" % generation

func _generations() -> Array[int]:
	var result: Array[int] = []
	var directory := DirAccess.open(_directory)
	if directory == null:
		return result
	for filename in directory.get_files():
		if filename.length() != 19 or not filename.begins_with("gen-") or not filename.ends_with(".ozsave"):
			continue
		var digits := filename.substr(4, 8)
		if not digits.is_valid_int():
			continue
		var generation := digits.to_int()
		if generation >= 1 and _filename(generation) == filename:
			result.append(generation)
	result.sort()
	return result

func _read(path: String, generation: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": "corrupt"}
	if file.get_length() != RECORD_SIZE:
		file.close()
		return {"status": "corrupt"}
	var payload := file.get_buffer(RECORD_SIZE)
	file.close()
	return decode(payload, generation)

func load_latest() -> Dictionary:
	var generations := _generations()
	if generations.is_empty():
		return {"status": "missing"}
	if generations.size() > MAX_GENERATIONS:
		return {"status": "limit"}
	var latest: int = generations.back()
	generations.reverse()
	for generation in generations:
		var result := _read(_directory.path_join(_filename(generation)), generation)
		if result["status"] == "incompatible":
			return result
		if result["status"] == "ok":
			result["recovered"] = generation != latest
			return result
	return {"status": "corrupt"}

func save(state: Dictionary) -> Dictionary:
	if not valid_state(state):
		return {"status": "invalid"}
	if DirAccess.make_dir_recursive_absolute(_directory) != OK:
		return {"status": "io_error"}
	# Atomic, non-recursive mkdir is the acquisition operation; never use a
	# check-then-create or remove another writer's directory on failure.
	var lock_path := _directory.path_join(WRITE_LOCK)
	var acquired := DirAccess.make_dir_absolute(lock_path)
	if acquired != OK:
		return {"status": "writer_locked" if acquired == ERR_ALREADY_EXISTS or DirAccess.dir_exists_absolute(lock_path) else "io_error"}
	var result := _save_locked(state)
	# Release only after the complete save attempt. A failed release must not
	# turn a successfully published generation into a reported failed write.
	if DirAccess.remove_absolute(lock_path) != OK:
		result["lock_retained"] = true
	return result

func _save_locked(state: Dictionary) -> Dictionary:
	var generations := _generations()
	if generations.size() >= MAX_GENERATIONS:
		return {"status": "limit"}
	if not generations.is_empty():
		var previous := load_latest()
		# Never append to a profile whose newest supported state cannot be recovered.
		if previous["status"] != "ok":
			return previous
	var generation: int = 1 if generations.is_empty() else int(generations.back()) + 1
	var payload := encode(state, generation)
	if payload.is_empty():
		return {"status": "limit"}
	var target := _directory.path_join(_filename(generation))
	var temporary := target + ".tmp-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return {"status": "io_error"}
	file.store_buffer(payload)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or _read(temporary, generation)["status"] != "ok":
		return {"status": "io_error"}
	# Publish only after closing and verifying the staged record. Same-directory rename.
	if FileAccess.file_exists(target) or DirAccess.rename_absolute(temporary, target) != OK:
		return {"status": "io_error"}
	return {"status": "ok", "generation": generation}
