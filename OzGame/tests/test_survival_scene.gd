extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://survival/play_codec.gd")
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
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene.capture_play_state()["schema"] == 3, "legacy default")
	check(scene._enable_survival(), "opt-in survival")
	var directory := ProjectSettings.globalize_path("user://oz-survival-scene-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,Codec)
	scene.set("_outbreak_store",store)
	var start: Dictionary = scene.capture_play_state()
	check(start["schema"] == 4 and start["survival"]["supplies"]["pack"]["counts"].is_empty(), "initial schema 4")
	check(scene._survival_command(KEY_G), "loot at spawn")
	check(not scene._survival_command(KEY_H), "no sleep outside")
	var tick: int = scene.simulation().clock.tick_of_day()
	for i in range(120):
		scene._physics_process(0.0)
	check(scene.simulation().clock.tick_of_day() == tick+120, "scheduler advances exactly once")
	var current: Dictionary = scene.capture_play_state()
	check(not current.is_empty() and current["survival"]["needs"]["hunger"] == 120, "real scene needs ticks")
	check(scene._survival_command(KEY_1) and scene._survival_command(KEY_2), "consume")
	check(scene.simulation().registry.apply_survival_damage(1,20), "fixture damage")
	check(scene.get("_survival").observe_hit() and scene._survival_command(KEY_3), "treat")
	var saved: Dictionary = scene.capture_play_state()
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == saved, "F5 handler saves schema 4")
	for i in range(30):
		scene._physics_process(0.0)
	check(scene.capture_play_state() != saved, "state progresses")
	var bad: Dictionary = saved.duplicate(true)
	bad["survival"]["needs"]["tick"] += 1
	var before: Dictionary = scene.capture_play_state()
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before, "invalid load atomic")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved, "F9 handler restores all state")
	check(scene.get_node("HUD/OutbreakStatus").text.contains("Sanidade"), "HUD present")
	scene.simulation().registry.mark_dead(1)
	scene._physics_process(0.0)
	scene._handle_save_action("save")
	check(scene.player_dead() and store.load_latest().get("generation") == 1, "death cannot overwrite")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(not scene.player_dead() and scene.capture_play_state() == saved, "F9 from death")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SURVIVAL_SCENE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SURVIVAL_SCENE_PASS")
	quit(0 if failures == 0 else 1)
