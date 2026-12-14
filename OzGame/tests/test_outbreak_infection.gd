extends SceneTree
const Infection = preload("res://outbreak/infection_state.gd")
var _checks: int = 0
var _failures: int = 0

func check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: " + description)

func make(chance: int = 10000, seed: int = 7):
	var model = Infection.new()
	check(model.configure([2, 3, 4, 5], chance, seed), "configure synthetic policy")
	return model

func _initialize() -> void:
	var model = Infection.new()
	check(model.snapshot().is_empty() and not model.expose() and not model.advance_ticks(), "unconfigured rejected")
	check(not model.configure([2, 3, 4], 10000, 7), "wrong duration count")
	check(not model.configure([2, 0, 4, 5], 10000, 7), "zero duration")
	check(not model.configure([2, 3.0, 4, 5], 10000, 7), "noninteger duration")
	check(not model.configure([2, 3, 4, 5], 10001, 7), "chance range")
	check(not model.configure([2, 3, 4, 5], 10000, 0), "seed range")
	var policy := [2, 3, 4, 5]
	check(model.configure(policy, 10000, 7), "valid configuration")
	policy[0] = 99
	check(not model.configure([1, 1, 1, 1], 0, 1), "policy immutable")
	check(model.stage() == 0 and model.ticks_remaining() == 0, "healthy")
	var healthy: Dictionary = model.snapshot()
	check(model.advance_ticks(100) and model.snapshot() == healthy, "healthy time does not change RNG")
	check(model.expose() and model.stage() == 1 and model.ticks_remaining() == 2, "exposure is not transformation; policy copied")
	var exposed: Dictionary = model.snapshot()
	check(not model.expose() and model.snapshot() == exposed, "duplicate exposure rejected")
	check(model.advance_ticks(0) and model.snapshot() == exposed, "zero ticks")
	check(not model.advance_ticks(-1) and not model.advance_ticks(1.5) and not model.advance_ticks(Infection.MAX_BATCH + 1) and model.snapshot() == exposed, "invalid ticks atomic")
	check(model.advance_ticks() and model.stage() == 1 and model.ticks_remaining() == 1, "partial exposed")
	check(model.advance_ticks() and model.stage() == 2 and model.ticks_remaining() == 3, "infected boundary")
	check(model.advance_ticks(3) and model.stage() == 3 and model.ticks_remaining() == 4, "symptomatic boundary")
	check(model.advance_ticks(4) and model.stage() == 4 and model.ticks_remaining() == 5, "critical boundary")
	check(model.advance_ticks(5) and model.stage() == 5 and model.ticks_remaining() == 0, "transformed boundary")
	var terminal: Dictionary = model.snapshot()
	check(not model.expose() and model.advance_ticks(Infection.MAX_BATCH) and model.snapshot() == terminal, "terminal immutable")
	var cleared = make(0)
	cleared.expose()
	check(cleared.advance_ticks(50) and cleared.stage() == 0 and cleared.ticks_remaining() == 0, "fictional exposure can clear")
	check(cleared.expose(), "new exposure allowed after clearance")
	var batched = make()
	var stepped = make()
	batched.expose()
	stepped.expose()
	batched.advance_ticks(10)
	for i in range(10):
		stepped.advance_ticks()
	check(batched.snapshot() == stepped.snapshot(), "batch equals individual ticks")
	var restored = make()
	check(restored.restore(batched.snapshot()) and restored.snapshot() == batched.snapshot(), "restore round trip")
	restored.advance_ticks(4)
	batched.advance_ticks(4)
	check(restored.snapshot() == batched.snapshot(), "restored progression")
	var before: Dictionary = restored.snapshot()
	for key in ["schema", "chance", "stage", "remaining", "rng_state"]:
		var bad: Dictionary = before.duplicate(true)
		bad[key] = -1
		check(not restored.restore(bad) and restored.snapshot() == before, "invalid " + key + " atomic")
	var wrong: Dictionary = before.duplicate(true)
	wrong["durations"][0] = 8
	check(not restored.restore(wrong) and restored.snapshot() == before, "reject policy mismatch")
	var extra: Dictionary = before.duplicate(true)
	extra["extra"] = 1
	check(not restored.restore(extra), "reject unknown field")
	var alias: Dictionary = restored.snapshot()
	alias["durations"][0] = 999
	check(restored.snapshot() == before, "snapshot cannot mutate policy")
	for seed in [1, 7, 1000000, 2147483646]:
		var first = make(5000, seed)
		var second = make(5000, seed)
		first.expose()
		second.expose()
		first.advance_ticks(2)
		second.advance_ticks(2)
		check(first.snapshot() == second.snapshot(), "seeded exposure reproducibility")
	var mid = make()
	var continued = make()
	mid.expose()
	mid.advance_ticks(1)
	check(continued.restore(mid.snapshot()), "restore before RNG transition")
	mid.advance_ticks(1)
	continued.advance_ticks(1)
	check(mid.snapshot() == continued.snapshot(), "RNG preserved across restore")
	print("OZ_INFECTION_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_INFECTION_PASS")
	quit(0 if _failures == 0 else 1)
