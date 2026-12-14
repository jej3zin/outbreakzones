extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Infection = preload("res://outbreak/infection_state.gd")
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
	print("OZ_CIVILIANS_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_CIVILIANS_PASS")
	quit(0 if _failures == 0 else 1)
