extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Probe = preload("res://performance/shelter_frame_probe.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world = Preview.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	world.get_node("Actors/Player").set_physics_process(false)
	check(world._enable_shelter(), "enable shelter")
	world.set("_shelter_perf",true)
	check(Probe.prepare(world), "prepare controlled workload")
	var site: RefCounted = world.get("_shelter")
	check(site.structure_count() == Probe.STRUCTURES, "authoritative structures")
	check(world.get_node("ShelterStructures").visible_count() == Probe.STRUCTURES, "projected structures")
	check(not Probe.prepare(world), "no duplicate fixture")
	check(world.capture_play_state().is_empty(), "benchmark cannot capture gameplay save")
	check(not world._survival_command(KEY_G) and not world._shelter_command(KEY_T,Vector3i(10,3,0)), "benchmark rejects input")
	var tick: int = world.simulation().clock.tick_of_day()
	for i in range(120):
		world._physics_process(0.0)
	check(world.simulation().clock.tick_of_day() == tick+120 and not world.player_dead(), "simulation active")
	check(site.structure_count() == Probe.STRUCTURES and world.get_node("ShelterStructures").visible_count() == Probe.STRUCTURES, "stable workload")
	world.queue_free()
	await process_frame
	print("OZ_SHELTER_GRAPHICS_FIXTURE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_GRAPHICS_FIXTURE_PASS")
	quit(0 if failures == 0 else 1)
