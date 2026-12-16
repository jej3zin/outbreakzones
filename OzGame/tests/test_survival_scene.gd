extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://survival/play_codec.gd")
const Layout = preload("res://world/building_layout.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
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
	# A real queued F5 consumes exactly one simulation tick, unlike the
	# direct handler fixture above; no frozen needs while holding movement.
	var save_tick: int = scene.simulation().clock.tick_of_day()
	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var queued: Dictionary = scene.capture_play_state()
	check(scene.simulation().clock.tick_of_day() == save_tick+1 and queued["survival"]["needs"]["tick"] == saved["survival"]["needs"]["tick"]+1, "queued F5 accounts for tick")
	check(store.load_latest().get("generation") == 2 and store.load_latest().get("state") == queued, "queued F5 synchronized save")
	# Restore a valid upper floor fixture. Update both projections of registry.
	var upper: Dictionary = saved.duplicate(true)
	var position := Vector2(Layout.descriptor(Vector2i.ZERO)["origin"]) + Vector2(148,116)
	upper["play"]["player"]["position"] = position
	for section in [upper["play"]["registry"],upper["survival"]["registry"]]:
		section["entities"][0]["pixel"] = Vector2i(position)
		section["entities"][0]["floor"] = 1
	check(scene.restore_play_state(upper) and scene.floor_level() == 1, "restore sheltered upper floor")
	body.set_physics_process(false)
	check(scene._survival_command(KEY_H) and scene.get("_survival_sleeping"), "sleep in shelter")
	check(not scene.queue_player_attack_at(Vector2i(position)+Vector2i.RIGHT) and not body.request_outbreak_dodge(Vector2.RIGHT) and not scene._survival_command(KEY_G), "sleep blocks attack dodge loot")
	var sleeping: Dictionary = scene.capture_play_state()
	scene._physics_process(0.0)
	var rested: Dictionary = scene.capture_play_state()
	check(rested["survival"]["needs"]["energy"] == mini(108000,sleeping["survival"]["needs"]["energy"]+4), "actual sleep recovery")
	var r = scene.simulation().registry
	var enemy: int = r.spawn_at(Vector2i(position)+Vector2i(3,0),1)
	check(enemy > 0 and r.expose(enemy), "same floor threat fixture")
	r.advance_ticks(480)
	check(r.entity(enemy)["state"] == Registry.State.TRANSFORMED and scene._survival_threatened(), "actual transformed threat")
	scene._physics_process(0.0)
	check(not scene.get("_survival_sleeping") and not scene._survival_command(KEY_H), "threat wakes and blocks sleep")
	for i in range(12):
		if scene.player_dead():
			break
		scene._physics_process(0.0)
	var injured: Dictionary = scene.capture_play_state()
	check(not injured.is_empty() and r.entity(1)["health"] < 80 and injured["survival"]["injuries"]["bleeding"] > 0 and injured["survival"]["injuries"]["observed_hp"] == r.entity(1)["health"], "AI attack creates real bleeding")
	# No stale dodge can continue after loss of sprint gate.
	body.reset_outbreak_dodge()
	body.set_survival_controls(true,false)
	check(body.request_outbreak_dodge(Vector2.RIGHT), "dodge fixture")
	body.set_survival_controls(false,false)
	check(body.get("_dodge_ticks") == 0 and not body.request_outbreak_dodge(Vector2.RIGHT), "lost gate cancels dodge")
	body.reset_outbreak_dodge()
	check(body.survival_activity() == 0, "reset clears activity")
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
