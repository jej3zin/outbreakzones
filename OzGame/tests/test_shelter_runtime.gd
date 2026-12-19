extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Sim = preload("res://outbreak/simulation.gd")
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
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Sim.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var session = Session.new()
	var cell := Vector3i(10,3,0)
	var origin := Vector2i(336,80)
	var target := Vector2i(336,144)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":Clock.TICKS_PER_DAY-1}), "midnight fixture")
	check(actors.configure([1,1,1,1],10000,2701) and actors.configure_combat(80,20,10,6), "actor policy")
	check(actors.spawn_at(origin) == 1 and actors.bind_player(1), "owner")
	check(actors.spawn_at(target) == 2 and actors.expose(2) and actors.advance_ticks(4), "infected")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,80,12), "AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors), "simulation")
	check(supplies.configure(actors,12000,16000), "pack")
	check(supplies.seed_container(origin,0,12000,16000,{"wood":3,"scrap":2}) == 1 and supplies.seal(), "source")
	check(session.configure(clock,actors,supplies), "session")
	check(session.take(1,"wood",3) and session.take(1,"scrap",2) and session.build_shelter(site,cell,"gate"), "built gate")
	check(sim.attach_shelter(site) and not sim.attach_shelter(site), "attach once")
	check(actors.spawn_at(Placement.center(cell)) == 0, "no spawn in obstacle")
	check(sim.tick_survival(Vector2i.ZERO,session,Session.Activity.REST,false,false,false), "midnight tick")
	check(clock.day_index() == 1 and clock.tick_of_day() == 0 and site.durability_view()[cell]["hp"] == 148, "one daily wear")
	check(controller.decision(2)["target_id"] == 0 and actors.actor_view(1)["health"] == 100, "AI loses blocked target")
	check(not actors.attack(2,1), "registry rejects blocked attack")
	check(actors.move_infected_step(2,Vector2i(0,-8)) and not actors.move_infected_step(2,Vector2i(0,-8)), "swept infected obstacle")
	check(session.set_shelter_gate(site,cell,true), "open")
	for i in range(6):
		check(sim.tick_survival(Vector2i.ZERO,session,Session.Activity.REST,false,false,false), "scheduled tick")
	check(controller.decision(2)["target_id"] == 1 and actors.actor_view(1)["health"] == 90, "actual AI attacks through open passage")
	check(site.durability_view()[cell]["hp"] == 148, "no repeat daily wear")
	check(session.set_shelter_gate(site,cell,false), "close")
	for i in range(6):
		check(sim.tick_survival(Vector2i.ZERO,session,Session.Activity.REST,false,false,false), "closed scheduled tick")
	check(controller.decision(2)["target_id"] == 0 and actors.actor_view(1)["health"] == 90, "closed blocks further actor attacks")
	check(site.durability_view()[cell]["hp"] == 138, "remembered target prompts one structural attack")
	var civilian: int = actors.spawn_at(Vector2i(336,90))
	check(civilian > 0 and not actors.move_step(civilian,Vector2i(0,8)), "civilian movement blocked")
	clock.set_paused(true)
	check(sim.tick(Vector2i.ZERO) and site.durability_view()[cell]["hp"] == 138, "pause no wear")
	print("OZ_SHELTER_RUNTIME_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
