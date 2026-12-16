extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Clock = preload("res://core/world_clock.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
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

func _initialize() -> void:
	var r = Registry.new()
	var g = Regions.new()
	var clock = Clock.new()
	var ai = Controller.new()
	check(r.configure([1, 1, 1, 1], 10000, 7) and r.configure_combat(5, 20, 30, 3), "registry policy")
	check(g.configure(r, 50, 40, 30, 80) and ai.configure(r, 80, 100, 5, 5), "session policy")
	r.sync_active(Vector2i.ZERO)
	var z: int = r.spawn_at(Vector2i(32, 32))
	var civil: int = r.spawn_at(Vector2i(35, 32))
	r.expose(z)
	r.advance_ticks(4)
	var old := Checkpoint.capture(r, g, clock)
	var old_bytes := Codec.encode(old, 1)
	check(old_bytes.decode_s32(4) == 1 and Codec.decode(old_bytes, 1).get("state") == old, "legacy schema unchanged")
	check(ai.step() and Checkpoint.capture(r, g, clock, ai).is_empty(), "pending attack blocks save")
	check(ai.resolve_attacks() == [z] and r.entity(civil)["health"] == 70, "resolve attack first")
	r.mark_dead(civil)
	check(ai.step(2) and ai.resolve_attacks().is_empty(), "lost target cycle")
	var state := Checkpoint.capture(r, g, clock, ai)
	check(state.get("schema") == 2 and state["ai"]["brains"][0]["intent"]["state"] == Brain.State.LOST, "AI checkpoint")
	var bytes := Codec.encode(state, 2)
	check(not bytes.is_empty() and bytes.decode_s32(4) == 2 and Codec.decode(bytes, 2).get("state") == state, "AI binary round trip")
	var restored := Checkpoint.restore(Codec.decode(bytes, 2).get("state", {}))
	check(not restored.is_empty(), "restore session with AI")
	if restored.is_empty():
		quit(1)
		return
	var next = restored["controller"]
	var nr = restored["registry"]
	check(next.resolve_attacks().is_empty() and nr.entity(civil)["health"] == 0, "no attack replay")
	check(Checkpoint.capture(nr, restored["regions"], restored["clock"], next) == state, "checkpoint exact round trip")
	check(next.step() and ai.step() and next.decision(z) == ai.decision(z) and nr.entity(z) == r.entity(z), "continued lost memory and motion")
	next.resolve_attacks()
	ai.resolve_attacks()
	var bad := state.duplicate(true)
	bad["ai"]["brains"][0]["intent"]["memory_remaining"] = 999
	check(Checkpoint.restore(bad).is_empty() and Codec.encode(bad, 2).is_empty(), "invalid memory")
	bad = state.duplicate(true)
	bad["ai"]["brains"][0]["id"] = civil
	check(Checkpoint.restore(bad).is_empty(), "dead brain rejected")
	bad = state.duplicate(true)
	bad["ai"]["brains"].append(bad["ai"]["brains"][0].duplicate(true))
	check(Checkpoint.restore(bad).is_empty(), "duplicate brain rejected")
	bad = state.duplicate(true)
	bad["ai"]["brains"][0]["intent"]["floor"] = 1
	check(Checkpoint.restore(bad).is_empty(), "invalid target floor")
	var malformed := bytes.slice(0, bytes.size() - Codec.DIGEST_SIZE)
	malformed.encode_s32((Codec.HEADER_WORDS + 2 * Codec.ENTITY_WORDS + Codec.REGION_COUNT * Codec.REGION_WORDS + 4) * 4, 999)
	malformed.append_array(Codec.digest(malformed))
	check(Codec.decode(malformed, 2)["status"] == "corrupt", "brain count bounded")
	var directory := ProjectSettings.globalize_path("user://oz-ai-save-fixture-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store := Store.new(directory)
	check(store.save(old).get("generation") == 1 and store.save(state).get("generation") == 2, "append schema 2 after 1")
	check(store.load_latest().get("state") == state, "disk AI state")
	check(FileAccess.get_file_as_bytes(directory.path_join("outbreak-00000001.ozsave")) == old_bytes, "old bytes retained")
	check(store.save(old)["status"] == "incompatible", "schema 2 refuses schema 1 downgrade")
	check(store.load_latest().get("generation") == 2 and store.load_latest().get("state") == state, "AI checkpoint unchanged after downgrade attempt")
	check(not FileAccess.file_exists(directory.path_join("outbreak-00000003.ozsave")) and not DirAccess.dir_exists_absolute(directory.path_join(Store.WRITE_LOCK)), "downgrade publishes nothing and releases guard")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_AI_CHECKPOINT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_AI_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
