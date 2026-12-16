extends RefCounted
## Synthetic native proof: never opens the normal player profile.
const Store = preload("res://outbreak/checkpoint_store.gd")
static func finish(world: Node2D, mode: String, ok: bool) -> void:
	if ok:
		print("OZ_NATIVE_PLAY_PASS ", mode)
	else:
		push_error("OZ_NATIVE_PLAY_FAIL " + mode)
	world.get_tree().quit(0 if ok else 2)

static func run(world: Node2D, mode: String) -> void:
	var path := OS.get_environment("OZ_OUTBREAK_PLAY_FIXTURE")
	if DisplayServer.get_name() != "headless" or not path.is_absolute_path() or not path.get_file().begins_with("oz-outbreak-play-fixture-") or OS.get_cmdline_user_args().has("--oz-outbreak-perf"):
		finish(world, mode, false)
		return
	var dir := DirAccess.open(path)
	if dir == null:
		finish(world, mode, false)
		return
	var dirs := dir.get_directories()
	if (mode == "blocked" and dirs != PackedStringArray([Store.WRITE_LOCK])) or (mode != "blocked" and not dirs.is_empty()):
		finish(world, mode, false)
		return
	var names := dir.get_files()
	names.sort()
	var store := Store.new(path)
	world.set("_outbreak_store", store)
	var a: Dictionary = world.capture_play_state()
	if a.get("schema") != 3:
		finish(world, mode, false)
		return
	var b := a.duplicate(true)
	b["clock"]["tick_of_day"] = 36006
	b["player"]["position"] = Vector2(260.25,228.5)
	b["player"]["zoom"] = 3
	b["registry"]["entities"][0]["pixel"] = Vector2i(260,229)
	b["registry"]["entities"][0]["floor"] = 1
	b["registry"]["entities"][0]["health"] = 70
	b["registry"]["entities"][0]["cooldown"] = 12
	if mode == "write":
		if not names.is_empty() or store.load_latest()["status"] != "missing":
			finish(world, mode, false)
			return
		world._handle_save_action("save")
		if store.load_latest().get("state") != a or not world.restore_play_state(b):
			finish(world, mode, false)
			return
		world._handle_save_action("save")
		var latest := store.load_latest()
		finish(world, mode, latest.get("generation") == 2 and latest.get("state") == b and world.floor_level() == 1)
		return
	if names != PackedStringArray(["gen-00000001.ozsave","outbreak-00000001.ozsave","outbreak-00000002.ozsave","outbreak-00000003.ozsave.tmp-interrupted"]):
		finish(world, mode, false)
		return
	var result := store.load_latest()
	if mode == "blocked":
		finish(world, mode, result.get("generation") == 2 and result.get("state") == b and store.save(a)["status"] == "writer_locked" and DirAccess.dir_exists_absolute(path.path_join(Store.WRITE_LOCK)))
	elif mode == "read":
		if result.get("generation") != 2 or result.get("state") != b or result.get("recovered",true):
			finish(world, mode, false)
			return
		world._handle_save_action("load")
		finish(world, mode, world.capture_play_state() == b and world.floor_level() == 1 and world.get_node("Actors/Player").collision_mask == 5 and world.simulation().controller.resolve_attacks().is_empty())
	elif mode == "recover":
		if result.get("generation") != 1 or not result.get("recovered",false) or result.get("state") != a:
			finish(world, mode, false)
			return
		world._handle_save_action("load")
		if world.capture_play_state() != a or world.floor_level() != 0 or world.get_node("Actors/Player").collision_mask != 1:
			finish(world, mode, false)
			return
		world._handle_save_action("save")
		var latest := store.load_latest()
		finish(world, mode, latest.get("generation") == 3 and latest.get("state") == a)
	else:
		finish(world, mode, false)
