extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Clock = preload("res://core/world_clock.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Codec = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func write(path: String, payload: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "fixture write")
		return
	file.store_buffer(payload)
	file.close()

func _initialize() -> void:
	var r = Registry.new()
	var g = Regions.new()
	var clock = Clock.new()
	check(r.configure([2, 3, 4, 5], 10000, 7) and r.configure_combat(8, 20, 30, 4), "policy")
	g.configure(r, 50, 40, 30, 80)
	r.sync_active(Vector2i(-1, -1))
	var actor: int = r.spawn_at(Vector2i(-32, -32))
	r.expose(actor)
	r.advance_ticks(3)
	g.refresh()
	clock.advance_ticks(123)
	var a := Checkpoint.capture(r, g, clock)
	r.advance_ticks(11)
	clock.advance_ticks(11)
	clock.set_paused(true)
	g.refresh()
	var b := Checkpoint.capture(r, g, clock)
	var bytes := Codec.encode(a, 1)
	check(not bytes.is_empty() and bytes.size() <= Codec.MAX_BYTES, "bounded explicit binary")
	check(Codec.decode(bytes, 1).get("state") == a, "binary round trip")
	check(Codec.decode(Codec.encode(b, 2), 2).get("state") == b, "transformed state round trip")
	check(Codec.decode(bytes, 2)["status"] == "corrupt", "generation mismatch")
	check(Codec.decode(bytes.slice(0, 10), 1)["status"] == "corrupt", "truncated")
	var oversized := PackedByteArray()
	oversized.resize(Codec.MAX_BYTES + 1)
	check(Codec.decode(oversized, 1)["status"] == "corrupt", "size limit")
	var corrupt := bytes.duplicate()
	corrupt[24] = corrupt[24] ^ 1
	check(Codec.decode(corrupt, 1)["status"] == "corrupt", "checksum")
	var malformed := bytes.slice(0, bytes.size() - Codec.DIGEST_SIZE)
	malformed.encode_s32(12, Registry.MAX_ENTITIES + 1)
	malformed.append_array(Codec.digest(malformed))
	check(Codec.decode(malformed, 1)["status"] == "corrupt", "valid checksum invalid count")
	var bad := a.duplicate(true)
	bad["registry"]["entities"][0]["health"] = 0
	check(Codec.encode(bad, 1).is_empty(), "invalid state rejected before write")

	var directory := ProjectSettings.globalize_path("user://oz-outbreak-fixture-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store := Store.new(directory)
	check(store.load_latest()["status"] == "missing", "empty profile")
	check(store.save(bad)["status"] == "invalid", "invalid save")
	check(store.save(a).get("generation") == 1 and store.save(b).get("generation") == 2, "immutable generations")
	var lock_path := directory.path_join(Store.WRITE_LOCK)
	check(not DirAccess.dir_exists_absolute(lock_path), "writer released")
	check(DirAccess.make_dir_absolute(lock_path) == OK, "owner fixture lock")
	var reopened := Store.new(directory)
	check(reopened.save(a)["status"] == "writer_locked", "second writer refused")
	check(DirAccess.dir_exists_absolute(lock_path) and reopened.load_latest().get("state") == b, "guard preserved reader sees latest")
	check(DirAccess.remove_absolute(lock_path) == OK, "owner releases")
	write(directory.path_join("gen-00000099.ozsave"), PackedByteArray([1, 2, 3]))
	write(directory.path_join("outbreak-00000003.ozsave.tmp-interrupted"), Codec.encode(a, 3))
	check(reopened.load_latest().get("generation") == 2, "World and staging files ignored")
	corrupt = Codec.encode(b, 2)
	corrupt[24] = corrupt[24] ^ 1
	write(directory.path_join("outbreak-00000002.ozsave"), corrupt)
	var recovered := reopened.load_latest()
	check(recovered.get("generation") == 1 and recovered.get("recovered", false) and recovered.get("state") == a, "recover older generation")
	check(reopened.save(b).get("generation") == 3 and FileAccess.get_file_as_bytes(directory.path_join("outbreak-00000002.ozsave")) == corrupt, "append preserves corruption")
	var future := Codec.encode(b, 4)
	future = future.slice(0, future.size() - Codec.DIGEST_SIZE)
	future.encode_s32(4, 99)
	future.append_array(Codec.digest(future))
	write(directory.path_join("outbreak-00000004.ozsave"), future)
	check(reopened.load_latest()["status"] == "incompatible" and reopened.save(a)["status"] == "incompatible", "future schema blocks downgrade")
	check(FileAccess.get_file_as_bytes(directory.path_join("outbreak-00000004.ozsave")) == future, "future bytes preserved")
	check(not DirAccess.dir_exists_absolute(lock_path), "failed writer releases guard")
	check(FileAccess.get_file_as_bytes(directory.path_join("gen-00000099.ozsave")) == PackedByteArray([1, 2, 3]), "World fixture untouched")
	# An oversized generation may be a future format. Fail closed rather
	# than read an unbounded file or silently fall back to a legacy state.
	var oversized_path := directory.path_join("outbreak-00000005.ozsave")
	write(oversized_path, oversized)
	check(reopened.load_latest()["status"] == "limit", "oversized latest blocks fallback")
	check(reopened.save(a)["status"] == "limit", "oversized latest blocks append")
	check(FileAccess.get_file_as_bytes(oversized_path) == oversized and not FileAccess.file_exists(directory.path_join("outbreak-00000006.ozsave")), "oversized evidence preserved")
	check(not DirAccess.dir_exists_absolute(lock_path), "size rejection releases writer")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_OUTBREAK_DISK_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_OUTBREAK_DISK_PASS")
	quit(0 if failures == 0 else 1)
