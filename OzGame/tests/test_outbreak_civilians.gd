extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Infection = preload("res://outbreak/infection_state.gd")
const Terrain = preload("res://world/terrain.gd")
var _checks: int = 0
var _failures: int = 0

func check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: " + description)

func make():
	var registry = Registry.new()
	check(registry.configure([2, 3, 4, 5], 10000, 7), "configure")
	return registry

func reference_active(registry: RefCounted, center: Vector2i) -> Array[int]:
	var result: Array[int] = []
	var wanted := Terrain.wanted_chunks(center)
	for id in registry.all_ids():
		var actor: Dictionary = registry.entity(id)
		if actor["state"] != Registry.State.DEAD and wanted.has(actor["chunk"]):
			result.append(id)
			if result.size() == Registry.MAX_ACTIVE:
				break
	return result

func _initialize() -> void:
	var r = Registry.new()
	check(r.spawn(Vector2i.ZERO) == 0 and not r.advance_ticks(), "unconfigured rejected")
	check(not r.configure([0, 1, 1, 1], 10000, 7), "invalid policy")
	var durations := [2, 3, 4, 5]
	check(r.configure(durations, 10000, 7), "valid policy")
	durations[0] = 99
	check(not r.configure([1, 1, 1, 1], 0, 7), "immutable policy")
	check(r.spawn(Vector2i(4, 0)) == 0 and r.spawn(Vector2i.ZERO, 2) == 0, "invalid location")
	var a: int = r.spawn(Vector2i.ZERO)
	var b: int = r.spawn(Vector2i(3, 3))
	var upper: int = r.spawn(Vector2i.ZERO, 1)
	check(a == 1 and b == 2 and upper == 3 and r.count() == 3, "stable allocation")
	check(r.entity(a)["infection"]["durations"][0] == 2, "copied policy")
	check(r.entity(a)["infection"]["rng_state"] != r.entity(b)["infection"]["rng_state"], "separate RNG seeds")
	check(r.active_ids().is_empty(), "no active area before sync")
	check(r.sync_active(Vector2i.ZERO) and r.active_ids() == [a, upper], "initial active view")
	check(r.sync_active(Vector2i(3, 3)) and r.active_ids() == [b], "stream out and in")
	check(r.sync_active(Vector2i.ZERO) and r.active_ids() == [a, upper] and r.count() == 3, "no duplicates")
	check(not r.sync_active(Vector2i(99, 99)) and r.active_ids() == [a, upper], "invalid center atomic")
	check(r.set_threat(a, true) and r.entity(a)["state"] == Registry.State.FLEE, "civilian flee intent")
	check(r.set_threat(a, false) and r.entity(a)["state"] == Registry.State.ROUTINE, "resume routine")
	check(not r.set_threat(999, true), "unknown entity")
	check(r.relocate(a, Vector2i(1, 0)) and r.entity(a)["chunk"] == Vector2i(1, 0), "adjacent handoff")
	var before: Dictionary = r.entity(a)
	check(not r.relocate(a, Vector2i(3, 3)) and r.entity(a) == before, "no teleport")
	check(not r.relocate(upper, Vector2i(1, 0)) and r.entity(upper)["floor"] == 1, "upper cannot cross chunks")
	check(r.expose(b) and not r.expose(b), "duplicate exposure rejected")
	var exposed: Dictionary = r.entity(b)
	check(not r.advance_ticks(-1) and not r.advance_ticks(0.5) and not r.advance_ticks(Infection.MAX_BATCH + 1) and r.entity(b) == exposed, "invalid batch atomic")
	check(r.advance_ticks(0) and r.entity(b) == exposed, "zero batch")
	check(r.advance_ticks(14) and r.entity(b)["state"] == Registry.State.TRANSFORMED and r.entity(b)["id"] == b, "offscreen transformation preserves ID")
	check(not r.set_threat(b, true) and not r.expose(b), "transformed not civilian")
	check(r.sync_active(Vector2i(3, 3)) and r.active_ids() == [b], "transformed visible once")
	check(r.expose(a) and r.mark_dead(a) and not r.mark_dead(a), "death once")
	var dead: Dictionary = r.entity(a)
	check(r.advance_ticks(14) and r.entity(a) == dead and not r.expose(a) and not r.relocate(a, Vector2i.ZERO), "dead freezes")
	check(r.sync_active(Vector2i.ZERO) and r.active_ids() == [upper], "dead excluded")
	check(r.spawn(Vector2i.ZERO) == 4 and r.count() == 4, "dead IDs never reused")
	var alias: Dictionary = r.entity(upper)
	alias["state"] = Registry.State.DEAD
	alias["infection"]["durations"][0] = 999
	check(r.entity(upper)["state"] == Registry.State.ROUTINE and r.entity(upper)["infection"]["durations"][0] == 2, "view cannot mutate registry")
	var bounded = make()
	for i in range(Registry.MAX_ENTITIES):
		check(bounded.spawn(Vector2i.ZERO) == i + 1, "bounded ID allocation")
	check(bounded.spawn(Vector2i.ZERO) == 0 and bounded.count() == Registry.MAX_ENTITIES, "capacity hard limit")
	bounded.sync_active(Vector2i.ZERO)
	var active: Array = bounded.active_ids()
	check(active.size() == Registry.MAX_ACTIVE and active[0] == 1 and active[-1] == Registry.MAX_ACTIVE, "stable active budget")
	check(bounded.mark_dead(1) and bounded.active_ids().size() == Registry.MAX_ACTIVE and bounded.active_ids()[-1] == Registry.MAX_ACTIVE + 1, "deterministic replacement")
	check(bounded.spawn(Vector2i.ZERO) == 0, "death does not recycle capacity")
	var first = make()
	var second = make()
	first.spawn(Vector2i.ZERO)
	second.spawn(Vector2i.ZERO)
	first.expose(1)
	second.expose(1)
	first.advance_ticks(14)
	for i in range(14):
		second.advance_ticks()
	check(first.entity(1) == second.entity(1), "batch matches single ticks")
	# Cache equivalence under every mutation that can change membership.
	var cached = make()
	var walker: int = cached.spawn_at(Vector2i(-1025,32))
	var infected: int = cached.spawn_at(Vector2i(-1025,40))
	var migrant: int = cached.spawn(Vector2i(-3,0))
	cached.sync_active(Vector2i.ZERO)
	check(cached.active_ids().is_empty(), "warm empty cache")
	check(cached.move_step(walker,Vector2i.RIGHT) and cached.active_ids() == [walker], "civilian crosses into active area")
	cached.expose(infected)
	cached.advance_ticks(14)
	check(cached.move_infected_step(infected,Vector2i.RIGHT) and cached.active_ids() == [walker,infected], "infected crosses into active area")
	check(cached.relocate(migrant,Vector2i(-2,0)) and cached.active_ids() == [walker,infected,migrant], "relocation invalidates cache")
	var appended: int = cached.spawn(Vector2i.ZERO)
	check(cached.active_ids() == [walker,infected,migrant,appended], "spawn invalidates warm cache")
	var leaked: Array = cached.active_ids()
	leaked.clear()
	check(cached.active_ids() == [walker,infected,migrant,appended], "caller cannot mutate cached membership")
	check(cached.mark_dead(walker) and cached.active_ids() == [infected,migrant,appended], "death invalidates warm cache")
	check(cached.move_infected_step(infected,Vector2i.LEFT) and cached.active_ids() == [migrant,appended], "infected crosses out of area")
	var saved: Dictionary = cached.snapshot()
	var replacement = make()
	replacement.spawn(Vector2i.ZERO)
	replacement.sync_active(Vector2i.ZERO)
	check(replacement.active_ids() == [1], "restore target warmed")
	check(replacement.restore(saved) and replacement.active_ids() == [migrant,appended], "restore replaces stale cache")
	var physical = make()
	var pid: int = physical.spawn_at(Vector2i(-1025,32))
	physical.bind_player(pid)
	physical.sync_active(Vector2i.ZERO)
	check(physical.active_ids().is_empty() and physical.sync_player_position(Vector2i(-1024,32),0) and physical.active_ids() == [pid], "player chunk crossing invalidates membership")
	check(physical.sync_player_position(Vector2i(-1025,32),0) and physical.active_ids().is_empty(), "player crossing out invalidates membership")
	# 256 records across the entire world; compare the old selection algorithm at every center.
	var population = make()
	for y in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
		for x in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
			for j in range(4):
				population.spawn(Vector2i(x,y))
	check(population.count() == Registry.MAX_ENTITIES, "full population for cache oracle")
	for y in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
		for x in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
			var center := Vector2i(x,y)
			population.sync_active(center)
			var expected := reference_active(population,center)
			check(population.active_ids() == expected and population.active_ids() == expected, "cold and warm active oracle %s" % center)
			population.sync_active(center)
			check(population.active_ids() == expected, "same center oracle %s" % center)
	# Microbenchmark: same population and same center, warm cache versus original
	# membership algorithm operating on the exact registry records. No timing gate.
	population.sync_active(Vector2i.ZERO)
	population.active_ids()
	var raw: Dictionary = population.get("_records")
	var loops: int = 2000
	var start: int = Time.get_ticks_usec()
	for k in range(loops):
		var wanted := Terrain.wanted_chunks(Vector2i.ZERO)
		var ids: Array = raw.keys()
		ids.sort()
		var original: Array[int] = []
		for id in ids:
			var record: Dictionary = raw[id]
			if record["state"] != Registry.State.DEAD and wanted.has(record["chunk"]):
				original.append(int(id))
				if original.size() == Registry.MAX_ACTIVE:
					break
	var cold_us: int = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for k in range(loops):
		population.active_ids()
	var warm_us: int = Time.get_ticks_usec()-start
	print("OZ_ACTIVE_CACHE_BENCH ",JSON.stringify({"iterations":loops,"records":population.count(),"original_us":cold_us,"cached_us":warm_us,"scope":"membership lookup only; not frame time"}))
	# Scalar projection is fresh and identical to the authoritative full snapshot.
	check(population.actor_view(0).is_empty(), "unknown scalar view")
	var projected = make()
	projected.configure_combat(12,20,10,60)
	var healthy: int = projected.spawn_at(Vector2i(32,32))
	var changing: int = projected.spawn_at(Vector2i(36,32))
	projected.sync_active(Vector2i.ZERO)
	projected.expose(changing)
	for tick in range(16):
		for id in projected.all_ids():
			var full: Dictionary = projected.entity(id)
			var view: Dictionary = projected.actor_view(id)
			var expected := {"id":full["id"],"chunk":full["chunk"],"pixel":full["pixel"],"floor":full["floor"],"state":full["state"],"infection_stage":full["infection"]["stage"],"health":full["health"],"cooldown":full["cooldown"]}
			check(view == expected, "scalar view equals authoritative projection")
			view["state"] = Registry.State.DEAD
			view["pixel"] = Vector2i(99999,99999)
			check(projected.entity(id) == full, "scalar view cannot mutate authority")
		if tick == 14:
			check(projected.attack(changing,healthy), "projection fixture damage and cooldown")
		projected.advance_ticks()
	projected.mark_dead(changing)
	var restored = make()
	restored.configure_combat(12,20,10,60)
	check(restored.restore(projected.snapshot()), "projection fixture restore")
	for id in projected.all_ids():
		check(restored.actor_view(id) == projected.actor_view(id), "projection after restore")
	# Compare read paths over identical IDs in the same process.
	var view_ids: Array = population.all_ids()
	var full_sum: int = 0
	var scalar_sum: int = 0
	start = Time.get_ticks_usec()
	for repeat in range(100):
		for id in view_ids:
			var full: Dictionary = population.entity(id)
			full_sum += int(full["infection"]["stage"])+int(full["health"])
	var full_us: int = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for repeat in range(100):
		for id in view_ids:
			var view: Dictionary = population.actor_view(id)
			scalar_sum += int(view["infection_stage"])+int(view["health"])
	var scalar_us: int = Time.get_ticks_usec()-start
	check(full_sum == scalar_sum, "projection benchmark checksum")
	print("OZ_ACTOR_VIEW_BENCH ",JSON.stringify({"queries":25600,"full_us":full_us,"scalar_us":scalar_us,"scope":"read projection only; not FPS"}))
	print("OZ_CIVILIANS_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_CIVILIANS_PASS")
	quit(0 if _failures == 0 else 1)
