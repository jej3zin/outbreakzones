extends SceneTree
## Isolated domain microbenchmark, not a full tick or graphics benchmark.
## Spawn the record limit, seed observer once, 300 social samples per round.
## No repeated observation, work, hazards or teaching callback during timing.
const Preview=preload("res://outbreak/outbreak.tscn")
const Registry=preload("res://outbreak/civilian_registry.gd")
func _initialize() -> void:
	call_deferred("go")
func go() -> void:
	var scene=Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var sim: RefCounted=scene.simulation()
	var actors: RefCounted=sim.registry
	for i in range(Registry.MAX_ENTITIES-actors.count()):
		assert(actors.spawn_at(Vector2i(-2000,-2000))!=0)
	assert(actors.count()==256)
	var observer: RefCounted=sim.get("_npc_observer")
	assert(sim.clock.advance_ticks(60) and observer.observe(sim.clock,actors))
	for round in range(4):
		var begin:=Time.get_ticks_usec()
		for i in range(300):
			assert(sim.clock.advance_ticks(60) and sim.social.sample(observer))
		print("OZ_SOCIAL_BENCH ",round," ",Time.get_ticks_usec()-begin)
	var state: Dictionary=sim.social.checkpoint()
	print("OZ_SOCIAL_BENCH_CHECK ",state["people"].size()," ",JSON.stringify(state).sha256_text())
	scene.queue_free()
	await process_frame
	quit()
