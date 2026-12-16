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
	check(denied.get("status") == "out_of_range" and denied.get("reach") == 24, "body selected but too far")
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
	# Isolated one-on-one scene fixture: the owner faced two infected and
	# died before confirming a kill. Preserve normal damage, reach and cooldown.
	# Only the fixture removes the other NPCs; ordinary gameplay is unchanged.
	var duel = Preview.instantiate()
	root.add_child(duel)
	duel.set_physics_process(false)
	duel.get_node("Actors/Player").set_physics_process(false)
	var dr = duel.simulation().registry
	var dp: int = dr.player_id()
	for id in dr.all_ids():
		if id != dp:
			dr.mark_dead(id)
	var dpixel: Vector2i = dr.entity(dp)["pixel"]
	var dz: int = dr.spawn_at(dpixel+Vector2i(3,0))
	dr.expose(dz)
	dr.advance_ticks(480)
	dr.sync_active(Vector2i.ZERO)
	duel._refresh_preview()
	check(duel.marker_count() == 1 and dr.entity(dz)["health"] == 100, "isolated duel starts healthy")
	var count_before: int = dr.count()
	for strike in range(1,6):
		var enemy_pixel: Vector2i = dr.entity(dz)["pixel"]
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = true
		mouse.position = duel.get_canvas_transform() * Vector2(enemy_pixel-Vector2i(0,32))
		duel._unhandled_input(mouse)
		duel._physics_process(1.0/60.0)
		var result: Dictionary = duel.last_attack_result()
		check(result.get("status") == "hit" and result.get("id") == dz and result.get("damage") == 20 and result.get("health") == 100-strike*20 and dr.entity(dz)["health"] == 100-strike*20, "duel hit %d exact damage" % strike)
		if strike < 5:
			check(duel.queue_player_attack_at(enemy_pixel), "queue during cooldown %d" % strike)
			duel._physics_process(1.0/60.0)
			check(duel.last_attack_result().get("status") == "cooldown" and dr.entity(dz)["health"] == 100-strike*20, "duel cooldown prevents damage %d" % strike)
			# Finish the normal cooldown via the real scene/simulation tick.
			for tick in range(58):
				duel._physics_process(1.0/60.0)
	for tick in range(6):
		duel._physics_process(1.0/60.0)
	check(dr.entity(dz)["state"] == Registry.State.DEAD and dr.entity(dz)["health"] == 0 and dr.count() == count_before, "five hits kill without deleting identity")
	check(not dr.active_ids().has(dz) and duel.marker_count() == 0 and not duel.has_node("Actors/NPC_%d" % dz), "dead infected removed from presentation and active set")
	check(not duel.player_dead() and dr.entity(dp)["health"] > 0, "single opponent duel survivable")
	for tick in range(60):
		duel._physics_process(1.0/60.0)
	check(duel.queue_player_attack_at(dpixel+Vector2i(3,0)), "queue after kill")
	duel._physics_process(1.0/60.0)
	check(duel.last_attack_result().get("status") == "no_target" and dr.entity(dz)["health"] == 0, "dead target cannot be attacked again")
	var duel_save: Dictionary = duel.capture_play_state()
	check(not duel_save.is_empty() and duel.restore_play_state(duel_save), "post-kill checkpoint restores")
	check(duel.simulation().registry.entity(dz)["state"] == Registry.State.DEAD and duel.marker_count() == 0, "dead infected stays dead after restore")
	duel.get_node("Actors/Player").set_physics_process(false)
	duel.queue_free()
	await process_frame
	# Directional attack only selects a living target in its cone and reach.
	var direction_registry = Registry.new()
	var direction_regions = Regions.new()
	var direction_ai = Controller.new()
	var direction_sim = Sim.new()
	direction_registry.configure([1,1,1,1],10000,7)
	direction_registry.configure_combat(12,20,10,60)
	direction_regions.configure(direction_registry,50,40,30,80)
	direction_ai.configure(direction_registry,120,120,12,120)
	var direction_player: int = direction_registry.spawn_at(Vector2i(64,32))
	var right: int = direction_registry.spawn_at(Vector2i(72,32))
	var left: int = direction_registry.spawn_at(Vector2i(56,32))
	direction_registry.bind_player(direction_player)
	direction_registry.expose(right)
	direction_registry.expose(left)
	direction_registry.advance_ticks(4)
	direction_registry.sync_active(Vector2i.ZERO)
	direction_sim.configure(Clock.new(),direction_registry,direction_regions,direction_ai)
	var swing: Dictionary = direction_sim.player_attack_result(Vector2i(120,32),true,true)
	check(swing.get("status") == "hit" and swing.get("id") == right and swing.get("knockback") == 4, "directional hit pushes selected infected")
	check(direction_registry.entity(right)["pixel"] == Vector2i(76,32) and direction_registry.entity(right)["health"] == 80 and direction_registry.entity(left)["health"] == 100, "push and damage authoritative, opposite target untouched")
	direction_registry.advance_ticks(60)
	check(direction_sim.player_attack_result(Vector2i(64,100),true,true).get("status") == "no_target", "directional miss respects cone")
	check(direction_registry.entity(direction_player)["cooldown"] == 0, "directional miss consumes no cooldown")
	# Physical player dodge: opt-in only and capped to 7 px per physics tick.
	var mobility = Preview.instantiate()
	root.add_child(mobility)
	var body = mobility.get_node("Actors/Player")
	var start_pos: Vector2 = body.position
	check(body.request_outbreak_dodge(Vector2.RIGHT) and not body.request_outbreak_dodge(Vector2.RIGHT), "dodge accepts once, rejects repeat")
	for i in range(7):
		await physics_frame
	check(body.position.x-start_pos.x >= 40.0 and body.position.x-start_pos.x <= 43.0, "dodge physical displacement bounded")
	check(body.outbreak_dodge_remaining() > 0 and not body.request_outbreak_dodge(Vector2.RIGHT), "dodge cooldown active")
	check(Vector2i(body.position.round()) == mobility.simulation().registry.entity(1)["pixel"], "dodge registry synchronized")
	var mobility_save: Dictionary = mobility.capture_play_state()
	check(not mobility_save.is_empty() and mobility.restore_play_state(mobility_save) and body.outbreak_dodge_remaining() == 0, "dodge transient state resets on restore")
	body.enable_outbreak_dodge(false)
	check(not body.request_outbreak_dodge(Vector2.RIGHT), "foundation and benchmark dodge disabled by default")
	mobility.queue_free()
	await process_frame
	# Visible, distinct frames and exact restoration without gameplay mutation.
	var animation_scene = Preview.instantiate()
	root.add_child(animation_scene)
	animation_scene.set_physics_process(false)
	var animation_body = animation_scene.get_node("Actors/Player")
	animation_body.set_physics_process(false)
	var sprite := animation_body.get_node("Visual") as Sprite2D
	var original_texture := sprite.texture
	var original_position := sprite.position
	var original_body_position: Vector2 = animation_body.position
	var effect = animation_scene.get_node("CombatFeedback")
	var animation_before: Dictionary = animation_scene.capture_play_state()
	var attempt := {"status":"hit","origin":Vector2i(16,16),"target":Vector2i(24,16),"damage":20}
	effect.show_attempt(attempt,12)
	effect.animate_player(sprite,Vector2.RIGHT)
	check(sprite.texture != original_texture and sprite.hframes == 3 and sprite.vframes == 3 and sprite.frame_coords == Vector2i(0,0), "attack windup uses dedicated atlas")
	effect._process(0.10)
	check(sprite.frame_coords == Vector2i(1,0) and sprite.position.x > original_position.x, "attack impact frame and lunge")
	effect._process(0.16)
	check(sprite.frame_coords == Vector2i(2,0), "attack recovery frame")
	effect._process(0.20)
	check(not effect.active() and sprite.texture == original_texture and sprite.position == original_position and sprite.hframes == 1 and sprite.vframes == 1 and sprite.frame == 0, "animation restores original sprite")
	effect.show_attempt(attempt,12)
	effect.animate_player(sprite,Vector2.LEFT)
	check(sprite.flip_h and sprite.frame_coords == Vector2i(0,0), "left attack mirrored")
	effect.show_attempt(attempt,12)
	effect.animate_player(sprite,Vector2.DOWN)
	check(not sprite.flip_h and sprite.frame_coords == Vector2i(0,1), "down attack pose")
	effect.show_attempt(attempt,12)
	effect.animate_player(sprite,Vector2.UP)
	check(sprite.frame_coords == Vector2i(0,2), "up attack pose")
	effect.clear_feedback()
	check(sprite.texture == original_texture and not sprite.flip_h and sprite.position == original_position, "interrupted animation restores original sprite")
	check(animation_body.position == original_body_position and animation_scene.capture_play_state() == animation_before, "animation has no simulation or save authority")
	animation_scene.queue_free()
	await process_frame
	# Player-only reach: shared NPC policy and checkpoint schema are unchanged.
	var reach_registry = Registry.new()
	var reach_regions = Regions.new()
	var reach_ai = Controller.new()
	var reach_sim = Sim.new()
	reach_registry.configure([1,1,1,1],10000,7)
	reach_registry.configure_combat(12,20,10,60)
	reach_regions.configure(reach_registry,50,40,30,80)
	reach_ai.configure(reach_registry,120,120,12,120)
	var rp: int = reach_registry.spawn_at(Vector2i(64,32))
	var rz: int = reach_registry.spawn_at(Vector2i(88,32))
	var beyond: int = reach_registry.spawn_at(Vector2i(39,32))
	reach_registry.bind_player(rp)
	reach_registry.expose(rz)
	reach_registry.expose(beyond)
	reach_registry.advance_ticks(4)
	reach_registry.sync_active(Vector2i.ZERO)
	reach_sim.configure(Clock.new(),reach_registry,reach_regions,reach_ai)
	check(reach_registry.combat_reach() == 12 and reach_registry.player_combat_reach() == 24, "asymmetric reach player 24 npc 12")
	check(not reach_registry.attack(rz,rp) and reach_registry.entity(rp)["health"] == 100 and reach_registry.entity(rz)["cooldown"] == 0, "infected cannot hit at 24 pixels")
	var boundary: Dictionary = reach_sim.player_attack_result(Vector2i(88,0))
	check(boundary.get("status") == "hit" and boundary.get("id") == rz and boundary.get("reach") == 24 and reach_registry.entity(rz)["health"] == 80, "body click hits at exact 24 pixel boundary")
	reach_registry.advance_ticks(60)
	var outside_reach: Dictionary = reach_sim.player_attack_result(Vector2i(39,0))
	check(outside_reach.get("status") == "out_of_range" and outside_reach.get("distance") == 25.0 and reach_registry.entity(beyond)["health"] == 100 and reach_registry.entity(rp)["cooldown"] == 0, "25 pixels rejected without damage or cooldown")
	check(reach_sim.player_attack_result(Vector2i(0,32),true).get("status") == "no_target", "directional attack respects 24 pixel limit")
	var directed: Dictionary = reach_sim.player_attack_result(Vector2i(128,32),true)
	check(directed.get("status") == "hit" and directed.get("id") == rz and reach_registry.entity(rz)["health"] == 60, "directional attack uses extended reach")
	check(reach_registry.snapshot()["combat"] == [12,20,10,60], "shared persisted policy remains unchanged")
	# Profile is explicit and bounded, separate from save authority.
	var profiler = preload("res://performance/outbreak_phase_profile.gd").new()
	var durations := [1,2,3,4,5,15]
	check(profiler.record("ordinary",false,durations), "phase sample accepted")
	durations[5] = 999
	check(profiler.record("ai",true,[2,3,5,7,11,28]) and profiler.record("regional_ai",true,[3,4,6,8,12,33]), "profile categories accepted")
	check(not profiler.record("bad",false,[1,2,3,4,5,6]) and not profiler.record("ordinary",false,[1]) and not profiler.record("ordinary",false,[-1,2,3,4,5,6]), "profile invalid inputs rejected")
	var report: Dictionary = profiler.report()
	check(report["samples"] == 3 and report["groups"]["all"]["total"]["p50_us"] == 28 and report["groups"]["ordinary"]["total"]["max_us"] == 15, "profile statistics and input copy")
	check(report["groups"]["presented"]["total"]["samples"] == 2 and report["groups"]["not_presented"]["total"]["samples"] == 1, "profile presentation classification")
	for i in range(4093):
		profiler.record("ordinary",false,[0,0,0,0,0,0])
	check(not profiler.record("ordinary",false,[0,0,0,0,0,0]) and profiler.report()["dropped"] == 1, "profile hard sample bound")
	print("OZ_PLAYER_COMBAT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_PLAYER_COMBAT_PASS")
	quit(0 if failures == 0 else 1)
