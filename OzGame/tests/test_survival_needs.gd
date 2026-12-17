extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Needs = preload("res://survival/needs.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + description)

func player():
	var actors = Registry.new()
	check(actors.configure([2,3,4,5],10000,7), "actor policy")
	check(actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1), "player bound")
	return actors

func _initialize() -> void:
	var clock = Clock.new()
	var actors = player()
	var needs = Needs.new()
	check(not needs.sync(Needs.Activity.REST) and needs.snapshot().is_empty(), "unconfigured")
	check(not needs.configure(null,actors) and needs.configure(clock,actors), "configure")
	check(not needs.configure(clock,actors), "immutable binding")
	var initial: Dictionary = needs.snapshot()
	check(initial["hunger"] == 0 and initial["thirst"] == 0 and initial["energy"] == Needs.LIMIT and initial["stamina"] == Needs.LIMIT, "initial meters")
	check(needs.can_sprint(), "initial sprint allowance")
	check(clock.advance_ticks(60) and needs.sync(Needs.Activity.SPRINT), "sprint tick")
	var sprint: Dictionary = needs.snapshot()
	check(sprint["hunger"] == 180 and sprint["thirst"] == 240 and sprint["energy"] == Needs.LIMIT-180 and sprint["stamina"] == Needs.LIMIT-1800, "exact rates")
	check(needs.sync(Needs.Activity.SPRINT) and needs.snapshot() == sprint, "no double advance")
	for invalid in [-1,3,1.0,true,"walk"]:
		check(not needs.sync(invalid) and needs.snapshot() == sprint, "invalid activity atomic")
	clock.set_paused(true)
	check(clock.advance_ticks(600) and needs.sync(Needs.Activity.REST) and needs.snapshot() == sprint and not needs.can_sprint(), "pause no aging")
	clock.set_paused(false)
	check(clock.advance_ticks(90) and needs.sync(Needs.Activity.REST), "rest")
	check(needs.snapshot()["stamina"] == Needs.LIMIT, "stamina recovery bounded")
	check(needs.snapshot()["energy"] == Needs.LIMIT-270, "awake rest distinct from sleep")
	var supplies = Containers.new()
	check(supplies.configure(actors,5000,5000), "supplies configured")
	var source: int = supplies.seed_container(Vector2i(32,32),0,5000,5000,{"food":2,"water":2,"cloth":1})
	check(source > 0 and supplies.seal(), "seed supplies")
	check(supplies.take(1,source,"food",2) and supplies.take(1,source,"water",2) and supplies.take(1,source,"cloth",1), "actual pack supplies")
	var before: Dictionary = needs.snapshot()
	var stock: Dictionary = supplies.snapshot()
	check(not needs.consume(2,supplies,"food") and not needs.consume(1,supplies,"cloth") and needs.snapshot() == before and supplies.snapshot() == stock, "invalid consumption atomic")
	check(clock.advance_ticks(1) and not needs.consume(1,supplies,"food"), "unsynced clock blocks consume")
	check(needs.sync(Needs.Activity.WALK), "sync pending tick")
	var foreign = Containers.new()
	var foreign_actors = player()
	foreign.configure(foreign_actors,5000,5000)
	foreign.seal()
	check(not needs.consume(1,foreign,"food"), "foreign ownership rejected")
	check(needs.consume(1,supplies,"food") and needs.snapshot()["hunger"] == 0 and supplies.pack_view(1)["counts"]["food"] == 1, "consume real food")
	check(needs.consume(1,supplies,"water") and needs.snapshot()["thirst"] == 0 and supplies.pack_view(1)["counts"]["water"] == 1, "consume real water")
	stock = supplies.snapshot()
	check(not needs.consume(1,supplies,"food") and not needs.consume(1,supplies,"water") and supplies.snapshot() == stock, "no wasted full meter consumption")
	clock.set_paused(true)
	check(not needs.consume(1,supplies,"water"), "paused action blocked")
	clock.set_paused(false)
	# Batch equivalence across midnight, same activity, exact integer rates.
	var c1 = Clock.new()
	var c2 = Clock.new()
	var n1 = Needs.new()
	var n2 = Needs.new()
	var midnight: Dictionary = {"schema":1,"day_index":3,"tick_of_day":Clock.TICKS_PER_DAY-10}
	check(c1.restore(midnight) and c2.restore(midnight), "midnight setup")
	check(n1.configure(c1,actors) and n2.configure(c2,actors), "parallel fixtures")
	check(c1.advance_ticks(120) and n1.sync(Needs.Activity.WALK), "batched step")
	for i in range(120):
		check(c2.advance_ticks(1) and n2.sync(Needs.Activity.WALK), "single step")
	check(n1.snapshot() == n2.snapshot() and c1.day_index() == 4, "partition and midnight equivalence")
	var saved: Dictionary = n1.snapshot()
	var restored = Needs.new()
	check(restored.configure(c1,actors) and restored.restore(saved) and restored.snapshot() == saved, "restore exact clock")
	for key in ["schema","owner","tick","hunger","thirst","energy","stamina"]:
		var invalid: Dictionary = saved.duplicate()
		invalid[key] = -1
		check(not restored.restore(invalid) and restored.snapshot() == saved, "invalid restore atomic")
	var invalid: Dictionary = saved.duplicate()
	invalid["extra"] = 1
	check(not restored.restore(invalid), "extra rejected")
	invalid = saved.duplicate()
	invalid["hunger"] = Needs.LIMIT+1
	check(not restored.restore(invalid), "meter overflow rejected")
	invalid = saved.duplicate()
	invalid["energy"] = 1.0
	check(not restored.restore(invalid), "float rejected")
	saved["hunger"] = 999
	check(restored.snapshot() == n1.snapshot(), "snapshot alias isolated")
	check(c1.advance_ticks(Needs.MAX_BATCH) and n1.sync(Needs.Activity.SPRINT), "bounded full-day batch")
	var drained: Dictionary = n1.snapshot()
	check(drained["hunger"] == Needs.LIMIT and drained["thirst"] == Needs.LIMIT and drained["energy"] == 0 and drained["stamina"] == 0 and not n1.can_sprint(), "clamps and sprint exhausted")
	check(c1.advance_ticks(Needs.MAX_BATCH+1) and not n1.sync(Needs.Activity.REST) and n1.snapshot() == drained, "oversized elapsed batch rejected")
	check(c2.restore(midnight) and not n2.sync(Needs.Activity.REST), "rewind rejected")
	# Empty stock cannot improve needs. Death cannot advance or consume.
	check(clock.advance_ticks(600) and needs.sync(Needs.Activity.WALK), "needs accumulate again")
	check(needs.consume(1,supplies,"water"), "last water")
	check(clock.advance_ticks(600) and needs.sync(Needs.Activity.WALK), "thirst returns")
	before = needs.snapshot()
	stock = supplies.snapshot()
	check(not needs.consume(1,supplies,"water") and needs.snapshot() == before and supplies.snapshot() == stock, "empty supply atomic")
	check(actors.mark_dead(1), "death")
	check(not needs.sync(Needs.Activity.REST) and not needs.consume(1,supplies,"food") and not needs.can_sprint() and needs.snapshot() == before, "dead player blocked")
	print("OZ_SURVIVAL_NEEDS_TESTS: %d checks, %d failures" % [_checks,_failures])
	if _failures == 0:
		print("OZ_SURVIVAL_NEEDS_PASS")
	quit(0 if _failures == 0 else 1)
