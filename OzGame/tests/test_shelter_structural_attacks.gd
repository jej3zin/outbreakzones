extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Placement = preload("res://shelter/placement.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var controller = Controller.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var session = Session.new()
	var cell := Vector3i(10,3,0)
	var origin := Vector2i(336,80)
	var enemy := Vector2i(336,140)
	check(actors.configure([1,1,1,1],10000,2701) and actors.configure_combat(12,20,10,6), "actor policy")
	check(actors.spawn_at(origin) == 1 and actors.bind_player(1), "owner")
	for i in range(2,4):
		check(actors.spawn_at(enemy) == i and actors.expose(i), "infected fixture")
	check(actors.advance_ticks(4) and actors.sync_active(Vector2i.ZERO), "active infected")
	check(controller.configure(actors,120,120,12,120) and site.configure(actors), "AI and placement")
	check(supplies.configure(actors,12000,16000), "pack")
	check(supplies.seed_container(origin,0,12000,16000,{"wood":3,"scrap":2}) == 1 and supplies.seal(), "source")
	check(session.configure(clock,actors,supplies), "session")
	check(session.take(1,"wood",3) and session.take(1,"scrap",2) and session.build_shelter(site,cell,"gate"), "gate")
	check(actors.attach_shelter(site), "attach")
	check(controller.step(6) and controller.resolve_attacks().is_empty(), "no contact")
	check(site.durability_view()[cell]["hp"] == 150 and not controller.decision(2).has("structure"), "no invented memory")
	check(site.first_attackable_obstacle(enemy,0,origin,11) == Placement.NO_OBSTACLE, "face out of reach")
	check(site.first_attackable_obstacle(enemy,0,origin,12) == cell, "face in reach though center is farther")
	check(not actors.attack_structure(1,cell,enemy), "civilian cannot attack structure via infected command")
	check(session.set_shelter_gate(site,cell,true), "open")
	check(not actors.attack_structure(2,cell,origin), "open gate not attackable")
	check(controller.step(6) and controller.resolve_attacks().is_empty(), "observe through open gate")
	check(controller.decision(2)["target_id"] == 1 and controller.decision(3)["target_id"] == 1, "both acquired memory")
	check(session.set_shelter_gate(site,cell,false), "close")
	check(controller.step(6), "lost contact")
	check(controller.decision(2).get("structure") == cell and controller.decision(3).get("structure") == cell, "both select same obstacle")
	check(controller.resolve_attacks().is_empty(), "structural hits not actor hits")
	check(site.durability_view()[cell]["hp"] == 130 and actors.actor_view(1)["health"] == 100, "two actual structural hits")
	check(actors.actor_view(2)["cooldown"] == 6 and actors.actor_view(3)["cooldown"] == 6, "shared cooldown")
	check(controller.resolve_attacks().is_empty() and not actors.attack_structure(2,cell,origin), "no duplicate attacks")
	check(site.durability_view()[cell]["hp"] == 130, "unchanged after rejection")
	for i in range(7):
		check(actors.advance_ticks(6) and controller.step(6), "attack cycle")
		controller.resolve_attacks()
	check(site.snapshot().is_empty() and site.projection_view().is_empty() and site.durability_view().is_empty(), "destroyed gate removed")
	check(not actors.attack_structure(2,cell,origin), "no hit on destroyed target")
	check(actors.can_sense(enemy,0,origin,0,120), "passage reopened")
	check(actors.advance_ticks(6) and controller.step(6), "reacquire after breach")
	controller.resolve_attacks()
	check(controller.decision(2)["target_id"] == 1 and not controller.decision(2).has("structure"), "actor targeting resumes")
	check(actors.actor_view(1)["health"] == 100, "no remote damage")
	check(not controller.snapshot().is_empty(), "resolved checkpoint boundary")
	print("OZ_SHELTER_STRUCTURAL_ATTACKS_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_STRUCTURAL_ATTACKS_PASS")
	quit(0 if failures == 0 else 1)
