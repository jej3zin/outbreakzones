extends RefCounted
## Outbreak-only immutable generations. Trusted local profile, cooperative writer guard.
const Codec = preload("res://outbreak/checkpoint_codec.gd")
const DEFAULT_DIRECTORY: String = "user://outbreak-dev/v1"
const WRITE_LOCK: String = "outbreak-writer.pending"
const MAX_GENERATIONS: int = 128
var _directory: String
var _codec: Script

func _init(directory: String = DEFAULT_DIRECTORY, codec: Script = Codec) -> void:
	_codec = codec
	_directory = ProjectSettings.globalize_path(directory)

func _filename(generation: int) -> String:
	return "outbreak-%08d.ozsave" % generation

func _generations() -> Array[int]:
	var result: Array[int] = []
	var directory := DirAccess.open(_directory)
	if directory == null:
		return result
	for filename in directory.get_files():
		if filename.length() != 24 or not filename.begins_with("outbreak-") or not filename.ends_with(".ozsave"):
			continue
		var digits := filename.substr(9, 8)
		if not digits.is_valid_int():
			continue
		var generation := digits.to_int()
		if generation >= 1 and _filename(generation) == filename:
			result.append(generation)
			if result.size() > MAX_GENERATIONS:
				break
	result.sort()
	return result

func _read(path: String, generation: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": "io_error"}
	var size := file.get_length()
	if size > _codec.MAX_BYTES:
		# Could be a newer format. Do not allocate or silently fall back.
		file.close()
		return {"status": "limit"}
	if size < 12 + _codec.DIGEST_SIZE:
		file.close()
		return {"status": "corrupt"}
	var payload := file.get_buffer(size)
	file.close()
	if payload.size() != size:
		return {"status": "io_error"}
	return _codec.decode(payload, generation)

func load_latest() -> Dictionary:
	if DirAccess.dir_exists_absolute(_directory) and DirAccess.open(_directory) == null:
		return {"status": "io_error"}
	var generations := _generations()
	if generations.is_empty():
		return {"status": "missing"}
	if generations.size() > MAX_GENERATIONS:
		return {"status": "limit"}
	var latest: int = generations.back()
	generations.reverse()
	for generation in generations:
		var result := _read(_directory.path_join(_filename(generation)), generation)
		if result["status"] != "corrupt":
			if result["status"] == "ok":
				result["recovered"] = generation != latest
			return result
	return {"status": "corrupt"}

func save(state: Dictionary) -> Dictionary:
	if _codec.encode(state, 1).is_empty():
		return {"status": "invalid"}
	if DirAccess.make_dir_recursive_absolute(_directory) != OK:
		return {"status": "io_error"}
	var lock_path := _directory.path_join(WRITE_LOCK)
	var acquired := DirAccess.make_dir_absolute(lock_path)
	if acquired != OK:
		return {"status": "writer_locked" if acquired == ERR_ALREADY_EXISTS or DirAccess.dir_exists_absolute(lock_path) else "io_error"}
	var result := _save_locked(state)
	if DirAccess.remove_absolute(lock_path) != OK:
		result["lock_retained"] = true
	return result

func _save_locked(state: Dictionary) -> Dictionary:
	if DirAccess.open(_directory) == null:
		return {"status": "io_error"}
	var generations := _generations()
	if generations.size() >= MAX_GENERATIONS:
		return {"status": "limit"}
	if not generations.is_empty():
		var previous := load_latest()
		if previous["status"] != "ok":
			return previous
		# A valid newer checkpoint must not lose player or AI sections.
		if state["schema"] < previous["state"]["schema"]:
			return {"status": "incompatible"}
	var generation: int = 1 if generations.is_empty() else int(generations.back()) + 1
	var payload: PackedByteArray = _codec.encode(state, generation)
	if payload.is_empty():
		return {"status": "limit"}
	var target := _directory.path_join(_filename(generation))
	var temporary := target + ".tmp-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if FileAccess.file_exists(temporary) or DirAccess.dir_exists_absolute(temporary):
		return {"status": "io_error"}
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return {"status": "io_error"}
	file.store_buffer(payload)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or _read(temporary, generation)["status"] != "ok":
		return {"status": "io_error"}
	if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target) or DirAccess.rename_absolute(temporary, target) != OK:
		return {"status": "io_error"}
	return {"status": "ok", "generation": generation}
