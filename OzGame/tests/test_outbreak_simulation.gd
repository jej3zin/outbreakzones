extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Clock = preload("res://core/world_clock.gd")
const Sim = preload("res://outbreak/simulation.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func make():
	var r = Registry.new()
	var g = Regions.new()
	var ai = Controller.new()
	var c = Clock.new()
	var sim = Sim.new()
	check(r.configure([1,1,1,1], 10000, 7) and r.configure_combat(5,20,10,6), "registry")
	check(g.configure(r,50,40,30,80) and ai.configure(r,80,100,5,12), "regional and AI")
	check(sim.configure(c,r,g,ai), "simulation configured")
	r.spawn_at(Vector2i(32,32))
	r.spawn_at(Vector2i(40,32))
	r.expose(1)
	return sim

func state(sim: RefCounted) -> Dictionary:
	return Checkpoint.capture(sim.registry, sim.regions, sim.clock, sim.controller)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var s = make()
	var t = make()
	var before := state(s)
	check(not s.tick(Vector2i(99,99)) and state(s) == before, "invalid center atomic")
	s.clock.set_paused(true)
	before = state(s)
	check(s.tick(Vector2i.ZERO) and state(s) == before, "pause freezes simulation")
	s.clock.set_paused(false)
	for i in range(5):
		s.tick(Vector2i.ZERO)
	check(s.registry.entity(1)["state"] == Registry.State.TRANSFORMED and s.controller.brain_count() == 0, "infection advances before AI cadence")
	check(s.tick(Vector2i.ZERO) and s.controller.brain_count() == 1 and s.registry.entity(2)["state"] == Registry.State.FLEE, "AI and flee at tick six")
	check(s.clock.tick_of_day() == 6, "single clock")
	for i in range(54):
		s.tick(Vector2i.ZERO)
	for i in range(60):
		t.tick(Vector2i.ZERO)
	check(state(s) == state(t), "deterministic scheduler")
	check(s.regions.region(Vector2i.ZERO)["era"] == Regions.Era.INFECTION, "regional cadence")
	var loaded := Checkpoint.restore(state(s))
	check(not loaded.is_empty(), "checkpoint at resolved boundary")
	if not loaded.is_empty():
		var resumed = Sim.new()
		check(resumed.configure(loaded["clock"],loaded["registry"],loaded["regions"],loaded["controller"]), "restore scheduler phase")
		for i in range(12):
			s.tick(Vector2i.ZERO)
			resumed.tick(Vector2i.ZERO)
		check(state(s) == state(resumed), "continued simulation equality")
	var preview = Preview.instantiate()
	root.add_child(preview)
	await process_frame
	check(preview.simulation().registry.count() == 9 and preview.marker_count() == 8, "preview visual registry")
	var status := preview.get_node_or_null("HUD/Status") as Label
	var population := preview.get_node_or_null("HUD/OutbreakStatus") as Label
	var notice := preview.get_node_or_null("HUD/SaveNotice") as Label
	check(status != null and status.text.contains("Outbreak DEV"), "preview HUD")
	check(population != null and population.text.contains("NPCs: 8"), "population HUD")
	var start: int = preview.simulation().clock.tick_of_day()
	for i in range(13):
		await physics_frame
	check(preview.simulation().clock.tick_of_day() >= start + 12, "scene advances simulation")
	check(preview.marker_count() == 8, "presentation does not duplicate actors")
	preview._handle_save_action("save")
	check(notice != null and notice.text.contains("indisponível"), "World save action disabled")
	preview._handle_save_action("load")
	check(notice != null and notice.text.contains("indisponível"), "World load action disabled")
	preview.queue_free()
	await process_frame
	print("OZ_SIMULATION_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_SIMULATION_PASS")
	quit(0 if failures == 0 else 1)
