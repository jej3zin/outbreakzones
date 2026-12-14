extends SceneTree
const Store = preload("res://world/save_store.gd")
const Terrain = preload("res://world/terrain.gd")
const World = preload("res://world/world.tscn")
var checks: int = 0
var failures: int = 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func write(path: String, payload: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "fixture write")
		return
	file.store_buffer(payload)
	file.close()

func _run() -> void:
	var directory := ProjectSettings.globalize_path("user://oz-save-fixture-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store := Store.new(directory)
	var a := {"seed": Terrain.SEED, "clock": {"schema":1,"day_index":83,"tick_of_day":99000}, "position": Vector2(208,224), "zoom":2}
	var b := {"seed": Terrain.SEED, "clock": {"schema":1,"day_index":364,"tick_of_day":107999}, "position": Vector2(-16,-16), "zoom":3}
	check(store.load_latest()["status"] == "missing", "empty profile")
	check(Store.valid_state(a) and Store.valid_state(b), "valid state")
	check(Store.encode(a,1).size() == Store.RECORD_SIZE, "fixed size")
	check(Store.decode(Store.encode(a,1),1).get("state") == a, "binary roundtrip")
	check(Store.decode(Store.encode(a,1),2)["status"] == "corrupt", "generation mismatch")
	var upper := a.duplicate(true)
	upper["position"] = Vector2(260,228)
	upper["floor"] = 1
	var upper_record := Store.encode(upper,1)
	check(upper_record.size() == Store.RECORD_SIZE and upper_record.decode_u32(4) == Store.UPPER_SCHEMA, "upper uses explicit schema 2")
	check(Store.decode(upper_record,1).get("state") == upper, "upper binary roundtrip")
	check(Store.encode(a,1).decode_u32(4) == Store.SCHEMA, "old ground schema preserved")
	var invalid_upper := upper.duplicate(true)
	invalid_upper["position"] = Vector2(16,16)
	check(not Store.valid_state(invalid_upper), "upper outside rejected")
	invalid_upper["position"] = Vector2(208,260)
	check(not Store.valid_state(invalid_upper), "upper closed entrance rejected")
	invalid_upper["position"] = upper["position"]
	invalid_upper["floor"] = 2
	check(not Store.valid_state(invalid_upper), "unknown floor rejected")
	var bad := a.duplicate(true)
	bad["position"] = Vector2(112,130)
	check(not Store.valid_state(bad), "wall position rejected")
	bad["position"] = Vector2(INF,0)
	check(not Store.valid_state(bad), "nonfinite position rejected")
	bad["position"] = Vector2(2049,0)
	check(not Store.valid_state(bad), "out of world rejected")
	bad = a.duplicate(true)
	bad["clock"]["tick_of_day"] = 108000
	check(store.save(bad)["status"] == "invalid", "invalid clock rejected")
	check(store.save(a).get("generation") == 1, "first save")
	check(store.save(b).get("generation") == 2, "second save")
	var lock_path := directory.path_join(Store.WRITE_LOCK)
	check(not DirAccess.dir_exists_absolute(lock_path), "successful writer releases guard")
	check(DirAccess.make_dir_absolute(lock_path) == OK, "simulate exclusive writer")
	var contender := Store.new(directory)
	check(contender.save(a)["status"] == "writer_locked", "second writer refused")
	check(DirAccess.dir_exists_absolute(lock_path), "contender preserves owner guard")
	check(contender.load_latest().get("generation") == 2, "published snapshot readable during write")
	check(not FileAccess.file_exists(directory.path_join("gen-00000003.ozsave")), "blocked writer publishes nothing")
	check(DirAccess.remove_absolute(lock_path) == OK, "fixture owner releases guard")
	var reopened := Store.new(directory)
	var latest := reopened.load_latest()
	check(latest.get("state") == b and not latest.get("recovered",true), "latest generation")
	write(directory.path_join("gen-00000003.ozsave.tmp-interrupted"), Store.encode(a,3))
	check(reopened.load_latest().get("generation") == 2, "unpublished staging ignored")
	var corrupt := Store.encode(b,2)
	corrupt[24] = corrupt[24] ^ 1
	write(directory.path_join("gen-00000002.ozsave"), corrupt)
	var recovered := reopened.load_latest()
	check(recovered.get("state") == a and recovered.get("recovered",false), "recover previous valid generation")
	check(FileAccess.file_exists(directory.path_join("gen-00000002.ozsave")), "corrupt original preserved")
	check(reopened.save(b).get("generation") == 3, "append after recovery without overwrite")
	var future := Store.encode(a,4).slice(0,Store.BODY_SIZE)
	future.encode_u32(4,99)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(future)
	future.append_array(hash.finish())
	write(directory.path_join("gen-00000004.ozsave"), future)
	check(reopened.load_latest()["status"] == "incompatible", "future version blocks downgrade")
	check(reopened.save(b)["status"] == "incompatible", "future version preserved")
	check(not DirAccess.dir_exists_absolute(lock_path), "failed save releases guard")
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	check(world.restore_state(a), "restore into actual world")
	check(world.snapshot_state() == a, "scene snapshot roundtrip")
	check(not world.get_node("Buildings").interior_id().is_empty(), "interior recomputed")
	check("28 de Junho" in world.get("_status").text, "calendar recomputed")
	check(not world.get_node("Weather/Effects").is_outside(), "weather shelter recomputed")
	var before: Dictionary = world.snapshot_state()
	check(not world.restore_state(bad) and world.snapshot_state() == before, "invalid restore atomic")
	check(world.restore_state(upper) and world.snapshot_state() == upper, "upper scene restore")
	check(world.floor_level() == 1 and world.get_node("Actors/Player").collision_mask == 5, "upper physics restored")
	check(world.restore_state(a) and world.floor_level() == 0, "old save restores ground")
	check(world.get_node("Actors/Player").collision_mask == 1, "old save restores ground collision")
	check(world.restore_state(b), "restore year end")
	check("Dia de Ano" in world.get("_status").text, "neutral day preserved")
	world.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SAVE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SAVE_PASS")
	quit(0 if failures == 0 else 1)
