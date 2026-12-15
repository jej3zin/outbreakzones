extends SceneTree
## Synthetic source-mode multiprocess fixture only. No normal player profile.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Clock = preload("res://core/world_clock.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")

func finish(mode: String, ok: bool) -> void:
	if ok:
		print("OZ_OUTBREAK_PROCESS_PASS " + mode)
	else:
		push_error("OZ_OUTBREAK_PROCESS_FAIL " + mode)
	quit(0 if ok else 2)

func fixture() -> Array:
	var r = Registry.new()
	var g = Regions.new()
	var clock = Clock.new()
	var ai = Controller.new()
	if not r.configure([1, 1, 1, 1], 10000, 7) or not r.configure_combat(5, 20, 30, 3) or not g.configure(r, 50, 40, 30, 80) or not ai.configure(r, 80, 100, 5, 5):
		return []
	r.sync_active(Vector2i.ZERO)
	var z: int = r.spawn_at(Vector2i(32, 32))
	var civilian: int = r.spawn_at(Vector2i(35, 32))
	if z != 1 or civilian != 2 or not r.expose(z) or not r.advance_ticks(4):
		return []
	clock.advance_ticks(4)
	g.refresh()
	var a := Checkpoint.capture(r, g, clock)
	if not ai.step() or ai.resolve_attacks() != [z] or not r.mark_dead(civilian):
		return []
	r.advance_ticks(2)
	clock.advance_ticks(2)
	if not ai.step(2) or not ai.resolve_attacks().is_empty():
		return []
	g.refresh()
	var b := Checkpoint.capture(r, g, clock, ai)
	r.advance_ticks(1)
	clock.advance_ticks(1)
	if not ai.step() or not ai.resolve_attacks().is_empty():
		return []
	var c := Checkpoint.capture(r, g, clock, ai)
	return [a, b, c]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path := OS.get_environment("OZ_OUTBREAK_PROCESS_FIXTURE")
	if args.size() != 1 or DisplayServer.get_name() != "headless" or not path.is_absolute_path() or not path.get_file().begins_with("oz-outbreak-process-fixture-") or not DirAccess.dir_exists_absolute(path):
		finish("invalid", false)
		return
	var mode: String = args[0]
	var store := Store.new(path)
	var lock_path := path.path_join(Store.WRITE_LOCK)
	if mode == "hold":
		# Independent fixture process owns the same mkdir guard; no simulated player writes.
		var ready := path.get_base_dir().path_join("owner-ready")
		var release := path.get_base_dir().path_join("owner-release")
		if DirAccess.make_dir_absolute(lock_path) != OK:
			finish(mode, false)
			return
		var marker := FileAccess.open(ready, FileAccess.WRITE)
		if marker == null:
			DirAccess.remove_absolute(lock_path)
			finish(mode, false)
			return
		marker.store_string("ready")
		marker.close()
		var deadline := Time.get_ticks_msec() + 20000
		while not FileAccess.file_exists(release) and Time.get_ticks_msec() < deadline:
			OS.delay_msec(25)
		var released := FileAccess.file_exists(release)
		var removed := DirAccess.remove_absolute(lock_path) == OK
		finish(mode, released and removed)
		return
	var states := fixture()
	if states.size() != 3:
		finish(mode, false)
		return
	if mode == "write":
		finish(mode, store.load_latest()["status"] == "missing" and store.save(states[0]).get("generation") == 1 and store.save(states[1]).get("generation") == 2 and store.save(states[2]).get("generation") == 3)
		return
	var result := store.load_latest()
	if mode == "blocked":
		finish(mode, result.get("generation") == 3 and result.get("state") == states[2] and store.save(states[0])["status"] == "writer_locked" and DirAccess.dir_exists_absolute(lock_path))
	elif mode == "read":
		var restored := Checkpoint.restore(result.get("state", {}))
		var ok: bool = result.get("generation") == 3 and result.get("state") == states[2] and not result.get("recovered", true) and not restored.is_empty()
		if ok:
			ok = restored["controller"].resolve_attacks().is_empty() and restored["registry"].entity(2)["health"] == 0 and restored["controller"].snapshot()["brains"][0]["intent"]["memory_remaining"] == 2
		finish(mode, ok)
	elif mode == "recover":
		if result.get("generation") != 2 or not result.get("recovered", false) or result.get("state") != states[1]:
			finish(mode, false)
			return
		var restored := Checkpoint.restore(result["state"])
		if restored.is_empty():
			finish(mode, false)
			return
		var r = restored["registry"]
		var ai = restored["controller"]
		var g = restored["regions"]
		var clock = restored["clock"]
		var ok: bool = ai.resolve_attacks().is_empty() and r.advance_ticks(1) and clock.advance_ticks(1) and ai.step() and ai.resolve_attacks().is_empty()
		var continued := Checkpoint.capture(r, g, clock, ai)
		finish(mode, ok and continued == states[2] and store.save(continued).get("generation") == 4)
	elif mode == "future":
		finish(mode, result["status"] == "incompatible" and store.save(states[2])["status"] == "incompatible")
	else:
		finish(mode, false)
