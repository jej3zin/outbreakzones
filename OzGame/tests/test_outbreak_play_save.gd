extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Codec = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var preview = Preview.instantiate()
	root.add_child(preview)
	await process_frame
	preview.set_physics_process(false)
	var body = preview.get_node("Actors/Player")
	body.set_physics_process(false)
	var camera = body.get_node("FollowCamera")
	var r = preview.simulation().registry
	body.position = Vector2(17.25, 16.5)
	check(r.sync_player_position(Vector2i(body.position.round()), 0), "fractional physical position")
	camera.set_zoom_level(3)
	var enemy: int = r.spawn_at(Vector2i(21,17))
	r.expose(enemy)
	r.advance_ticks(480)
	r.attack(enemy,1)
	var state: Dictionary = preview.capture_play_state()
	check(state.get("schema") == 3 and state["player"]["position"] == body.position and state["player"]["zoom"] == 3, "complete player view")
	check(r.entity(1)["health"] == 90, "player damage persisted")
	var bytes := Codec.encode(state,1)
	check(not bytes.is_empty() and bytes.decode_s32(4) == 3 and Codec.decode(bytes,1).get("state") == state, "schema 3 roundtrip")
	# Schema 3 always contains the schema 2 AI section, even with zero brains.
	var decoded := Codec.decode(bytes,1)
	check(decoded.get("status") == "ok" and decoded.get("state",{}).get("ai") == state.get("ai"), "schema 3 AI section decoded")
	var fresh := Checkpoint.restore(state)
	check(not fresh.is_empty() and fresh["registry"].player_id() == 1, "restored player binding")
	var bad := state.duplicate(true)
	bad["player"]["position"] = Vector2(100,100)
	check(Checkpoint.restore(bad).is_empty() and not preview.restore_play_state(bad) and preview.capture_play_state() == state, "mismatched body atomic")
	bad = state.duplicate(true)
	bad["player"]["zoom"] = 99
	check(Codec.encode(bad,1).is_empty(), "invalid zoom")
	bad = state.duplicate(true)
	bad["paused"] = true
	check(Checkpoint.restore(bad).is_empty(), "live paused mismatch")
	bad = state.duplicate(true)
	bad["player"]["id"] = 2
	check(Checkpoint.restore(bad).is_empty(), "wrong player ID")
	var directory := ProjectSettings.globalize_path("user://oz-play-save-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store := Store.new(directory)
	preview.set("_outbreak_store",store)
	preview._handle_save_action("save")
	check(store.load_latest().get("state") == state, "F5 handler saves full state")
	var legacy := state.duplicate(true)
	legacy["schema"] = 2
	legacy.erase("player")
	check(not Codec.encode(legacy,2).is_empty(), "valid older format fixture")
	check(store.save(legacy)["status"] == "incompatible", "schema 3 refuses schema 2 downgrade")
	check(store.load_latest().get("generation") == 1 and store.load_latest().get("state") == state and not FileAccess.file_exists(directory.path_join("outbreak-00000002.ozsave")), "player checkpoint preserved after downgrade")
	camera.set_zoom_level(1)
	r.mark_dead(1)
	preview._finish_player_death()
	var dead: Dictionary = preview.capture_play_state()
	check(dead.get("schema") == 3 and not Checkpoint.restore(dead).is_empty(), "dead checkpoint supported")
	check(preview.player_dead() and preview.restore_play_state(dead) and preview.player_dead(), "dead restored frozen")
	preview._handle_save_action("save")
	check(store.load_latest().get("generation") == 1, "game over does not overwrite")
	preview._handle_save_action("load")
	check(not preview.player_dead() and body.is_physics_processing() and preview.capture_play_state() == state, "F9 revives from prior save")
	body.set_physics_process(false)
	check(camera.zoom_level() == 3 and preview.simulation().registry.entity(1)["health"] == 90, "health and camera restored")
	# Valid upstairs state with exact physical position and matching logical authority.
	var upper := state.duplicate(true)
	var position := Vector2(Layout.descriptor(Vector2i.ZERO)["origin"]) + Vector2(148,116)
	upper["player"]["position"] = position
	upper["registry"]["entities"][0]["pixel"] = Vector2i(position)
	upper["registry"]["entities"][0]["floor"] = 1
	check(preview.restore_play_state(upper) and preview.floor_level() == 1 and body.collision_mask == 5 and preview.capture_play_state() == upper, "upper scene restore")
	body.set_physics_process(false)
	check(preview.restore_play_state(state) and preview.floor_level() == 0 and body.collision_mask == 1, "ground collision restored")
	body.set_physics_process(false)
	check(preview.capture_play_state() == state and preview.marker_count() == 9, "actors restored without duplicate player")
	# Exercise nonempty brain records before the trailing player words.
	var current = preview.simulation()
	current.controller.step()
	current.controller.resolve_attacks()
	var with_brains: Dictionary = preview.capture_play_state()
	check(not with_brains.is_empty() and not with_brains["ai"]["brains"].is_empty(), "schema 3 fixture contains brains")
	check(Codec.decode(Codec.encode(with_brains,2),2).get("state") == with_brains, "schema 3 with brains roundtrip")
	preview.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_PLAY_SAVE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_PLAY_SAVE_PASS")
	quit(0 if failures == 0 else 1)
