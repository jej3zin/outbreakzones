extends RefCounted
## Native exported fixture proof. Never opens the normal player's save directory.
const Store = preload("res://world/save_store.gd")
const Terrain = preload("res://world/terrain.gd")

static func finish(world: Node2D, mode: String, success: bool) -> void:
	if success:
		print("OZ_NATIVE_SAVE_PASS ", mode)
	else:
		push_error("OZ_NATIVE_SAVE_FAIL " + mode)
	world.get_tree().quit(0 if success else 2)

static func run(world: Node2D, mode: String) -> void:
	var path := OS.get_environment("OZ_WORLD_SAVE_FIXTURE")
	if DisplayServer.get_name() != "headless" or not path.is_absolute_path() or not path.get_file().begins_with("oz-world-save-fixture-"):
		finish(world, mode, false)
		return
	var dir := DirAccess.open(path)
	if dir == null:
		finish(world, mode, false)
		return
	var directories := dir.get_directories()
	if (mode == "blocked" and directories != PackedStringArray([Store.WRITE_LOCK])) or (mode != "blocked" and not directories.is_empty()):
		finish(world, mode, false)
		return
	var names := dir.get_files()
	names.sort()
	var store := Store.new(path)
	var a := {"seed": Terrain.SEED, "clock": {"schema":1,"day_index":83,"tick_of_day":99000}, "position": Vector2(208,224), "zoom":2}
	var b := {"seed": Terrain.SEED, "clock": {"schema":1,"day_index":364,"tick_of_day":107999}, "position": Vector2(-16,-16), "zoom":3}
	var upper := a.duplicate(true)
	upper["position"] = Vector2(260,228)
	upper["floor"] = 1
	if mode == "upper-write":
		if not names.is_empty() or store.load_latest()["status"] != "missing":
			finish(world, mode, false)
			return
		if not world.restore_state(a) or store.save(world.snapshot_state()).get("generation") != 1:
			finish(world, mode, false)
			return
		finish(world, mode, world.restore_state(upper) and world.floor_level() == 1 and store.save(world.snapshot_state()).get("generation") == 2)
		return
	if mode == "upper-read" or mode == "upper-recover":
		if names != PackedStringArray(["gen-00000001.ozsave","gen-00000002.ozsave"]):
			finish(world, mode, false)
			return
		var latest := store.load_latest()
		if mode == "upper-read":
			finish(world, mode, latest.get("generation") == 2 and latest.get("state") == upper and world.restore_state(upper) and world.snapshot_state() == upper and world.floor_level() == 1 and world.get_node("Actors/Player").collision_mask == 5)
		else:
			finish(world, mode, latest.get("generation") == 1 and latest.get("recovered",false) and world.restore_state(latest["state"]) and world.floor_level() == 0 and world.get_node("Actors/Player").collision_mask == 1 and world.snapshot_state() == a and world.restore_state(upper) and store.save(world.snapshot_state()).get("generation") == 3)
		return
	if mode == "write":
		if not names.is_empty() or store.load_latest()["status"] != "missing":
			finish(world, mode, false)
			return
		if not world.restore_state(a) or store.save(world.snapshot_state()).get("generation") != 1:
			finish(world, mode, false)
			return
		finish(world, mode, world.restore_state(b) and store.save(world.snapshot_state()).get("generation") == 2)
		return
	if names != PackedStringArray(["gen-00000001.ozsave","gen-00000002.ozsave","gen-00000003.ozsave.tmp-interrupted"]):
		finish(world, mode, false)
		return
	var result := store.load_latest()
	if mode == "blocked":
		finish(world, mode, result.get("generation") == 2 and store.save(a)["status"] == "writer_locked" and DirAccess.dir_exists_absolute(path.path_join(Store.WRITE_LOCK)))
	elif mode == "read":
		var ok: bool = result.get("generation") == 2 and result.get("state") == b and not result.get("recovered",true)
		finish(world, mode, ok and world.restore_state(b) and world.snapshot_state() == b and "Dia de Ano" in world.get("_status").text)
	elif mode == "recover":
		var ok: bool = result.get("generation") == 1 and result.get("state") == a and result.get("recovered",false)
		finish(world, mode, ok and world.restore_state(a) and world.snapshot_state() == a and not world.get_node("Buildings").interior_id().is_empty() and store.save(world.snapshot_state()).get("generation") == 3)
	else:
		finish(world, mode, false)
