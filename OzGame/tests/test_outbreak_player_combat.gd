extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Clock = preload("res://core/world_clock.gd")
const Sim = preload("res://outbreak/simulation.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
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
	var r = Registry.new()
	var g = Regions.new()
	var ai = Controller.new()
	var clock = Clock.new()
	var sim = Sim.new()
	check(r.configure([1,1,1,1], 10000, 7) and r.configure_combat(8,20,10,6), "policy")
	check(g.configure(r,50,40,30,80) and ai.configure(r,80,100,8,12), "regional and AI")
	var p: int = r.spawn_at(Vector2i(32,32))
	var z: int = r.spawn_at(Vector2i(36,32))
	check(not r.bind_player(z) and r.bind_player(p) and not r.bind_player(p), "first player identity")
	check(not r.move_step(p,Vector2i.RIGHT) and not r.steer(p,Vector2i(80,32)) and not r.set_threat(p,true) and not r.expose(p), "no NPC or infection authority over player")
	check(r.sync_player_position(Vector2i(33,32),0) and r.entity(p)["pixel"] == Vector2i(33,32), "physical sample")
	var before: Dictionary = r.entity(p)
	check(not r.sync_player_position(Vector2i(999,32),0) and not r.sync_player_position(Vector2i(33,32),1) and r.entity(p) == before, "invalid sample atomic")
	check(sim.configure(clock,r,g,ai), "simulation")
	r.expose(z)
	for i in range(6):
		sim.tick(Vector2i.ZERO)
	check(ai.decision(z)["target_id"] == p and r.entity(p)["health"] == 90, "infected selects and hits player")
	check(r.entity(p)["pixel"] == Vector2i(33,32) and r.entity(p)["state"] == Registry.State.ROUTINE, "no autonomous player steering")
	var hit: Dictionary = sim.player_attack_result(Vector2i(36,32)-Vector2i(0,40))
	check(hit.get("status") == "hit" and hit.get("damage") == 20 and r.entity(z)["health"] == 80, "player counterattack clicking head")
	check(sim.player_attack_result(Vector2i(36,32)).get("status") == "cooldown" and r.entity(z)["health"] == 80, "player cooldown")
	for i in range(6):
		sim.tick(Vector2i.ZERO)
	check(sim.player_attack_result(Vector2i(100,32)).get("status") == "no_target" and r.entity(p)["cooldown"] == 0, "miss does not consume cooldown")
	clock.set_paused(true)
	check(not sim.player_attack_at(Vector2i(36,32)), "paused combat rejected")
	clock.set_paused(false)
	check(Checkpoint.capture(r,g,clock,ai).is_empty(), "no incomplete player save")
	for i in range(48):
		sim.tick(Vector2i.ZERO)
	check(r.entity(p)["state"] == Registry.State.DEAD and r.entity(p)["health"] == 0, "player lethal damage")
	check(not sim.player_attack_at(Vector2i(36,32)) and not r.sync_player_position(Vector2i(34,32),0), "dead player cannot act")

	var w = Registry.new()
	w.configure([1,1,1,1],10000,7)
	w.configure_combat(80,20,10,6)
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var inside: int = w.spawn_at(origin + Vector2i(30,18))
	var outside: int = w.spawn_at(origin + Vector2i(30,-10))
	var upper: int = w.spawn_at(origin + Vector2i(30,18),1)
	w.bind_player(inside)
	w.expose(outside)
	w.expose(upper)
	w.advance_ticks(4)
	w.sync_active(Vector2i.ZERO)
	check(not w.attack(inside,outside) and not w.attack(upper,inside) and w.entity(inside)["health"] == 100, "wall and floor protect player")
	var wall_sim = Sim.new()
	var wall_regions = Regions.new()
	var wall_ai = Controller.new()
	wall_regions.configure(w,50,40,30,80)
	wall_ai.configure(w,120,120,12,120)
	wall_sim.configure(Clock.new(),w,wall_regions,wall_ai)
	check(wall_sim.player_attack_result(origin+Vector2i(30,-10)).get("status") == "blocked", "blocked attack diagnosis")
	check(w.entity(outside)["health"] == 100 and w.entity(inside)["cooldown"] == 0, "blocked attack no mutation")
	var far = Registry.new()
	var far_regions = Regions.new()
	var far_ai = Controller.new()
	var far_sim = Sim.new()
	far.configure([1,1,1,1],10000,7)
	far.configure_combat(12,20,10,60)
	far_regions.configure(far,50,40,30,80)
	far_ai.configure(far,120,120,12,120)
	var fp: int = far.spawn_at(Vector2i(32,32))
	var fz: int = far.spawn_at(Vector2i(64,32))
	far.bind_player(fp)
	far.expose(fz)
	far.advance_ticks(4)
	far.sync_active(Vector2i.ZERO)
	far_sim.configure(Clock.new(),far,far_regions,far_ai)
	var denied: Dictionary = far_sim.player_attack_result(Vector2i(64,-8))
	check(denied.get("status") == "out_of_range" and denied.get("reach") == 12, "body selected but too far")
	check(far.entity(fz)["health"] == 100 and far.entity(fp)["cooldown"] == 0, "range rejection no mutation")
	var stair = Registry.new()
	stair.configure([1,1,1,1],10000,7)
	var sid: int = stair.spawn_at(origin + Vector2i(148,116))
	stair.bind_player(sid)
	check(stair.sync_player_position(origin + Vector2i(148,116),1) and stair.entity(sid)["floor"] == 1, "stairs sample floor change")

	var preview = Preview.instantiate()
	root.add_child(preview)
	await process_frame
	var rr = preview.simulation().registry
	var player: Dictionary = rr.entity(rr.player_id())
	check(player["id"] == 1 and preview.marker_count() == 8 and rr.count() == 9, "actual scene has distinct player")
	var point: Vector2i = player["pixel"] + Vector2i(3,0)
	var enemy: int = rr.spawn_at(point)
	rr.expose(enemy)
	rr.advance_ticks(480)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = preview.get_canvas_transform() * Vector2(point - Vector2i(0,32))
	preview._unhandled_input(click)
	check(not preview.queue_player_attack_at(point), "one queued mouse action from transformed viewport coordinate")
	for i in range(3):
		await physics_frame
	check(rr.entity(enemy)["health"] == 80, "scene executes body click")
	check(preview.last_attack_result().get("status") == "hit" and "Acerto!" in preview.get_node("HUD/SaveNotice").text, "specific hit feedback")
	check(preview.get_node("CombatFeedback").active(), "visible attack feedback activated")
	rr.mark_dead(rr.player_id())
	for i in range(3):
		await physics_frame
	check(preview.player_dead() and preview.simulation().clock.is_paused() and not preview.get_node("Actors/Player").is_physics_processing(), "scene game over")
	check(not preview.queue_player_attack_at(point), "game over rejects input")
	preview.queue_free()
	await process_frame
	print("OZ_PLAYER_COMBAT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_PLAYER_COMBAT_PASS")
	quit(0 if failures == 0 else 1)
