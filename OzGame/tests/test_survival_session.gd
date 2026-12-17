extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Needs = preload("res://survival/needs.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func setup(clock: RefCounted, actors: RefCounted) -> Dictionary:
	var supplies = Containers.new()
	check(supplies.configure(actors,5000,5000), "pack")
	check(supplies.seed_container(Vector2i(32,32),0,5000,5000,{"food":2,"water":2,"bandage":2}) == 1, "source")
	check(supplies.seed_container(Vector2i(32,32),0,5000,5000,{"cloth":1}) == 2 and supplies.seal(), "topology")
	var session = Session.new()
	check(session.configure(clock,actors,supplies), "session")
	return {"session":session,"supplies":supplies}

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	check(actors.configure([2,3,4,5],10000,7), "actor policy")
	check(actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1), "player")
	var f: Dictionary = setup(clock,actors)
	var s = f["session"]
	var initial: Dictionary = s.snapshot()
	check(not initial.is_empty() and s.can_sprint(), "initial")
	check(not s.step(99,200,true,false,false) and not s.step(0,601,true,false,false) and not s.step(0,200,1,false,false) and s.snapshot() == initial, "invalid inputs atomic")
	check(not s.step(Session.Activity.SLEEP,200,false,false,false) and not s.step(Session.Activity.SLEEP,200,true,false,true), "sleep unsafe")
	check(s.take(1,"food",2) and s.take(1,"water",1) and s.take(1,"bandage",1), "loot")
	check(s.deposit(1,"food",1), "deposit")
	for i in range(120):
		check(s.step(Session.Activity.SPRINT,200,true,false,false), "sprint")
	check(clock.tick_of_day() == 120 and s.snapshot()["needs"]["energy"] == Needs.LIMIT-360, "one clock exact")
	check(s.consume("food") and s.consume("water") and not s.consume("food"), "real consumption")
	check(actors.apply_survival_damage(1,30) and not s.can_sprint() and s.snapshot().is_empty(), "unobserved hit prevents progress")
	check(not s.step(0,200,true,false,false) and s.observe_hit() and not s.can_sprint(), "record hit")
	check(not s.step(Session.Activity.SLEEP,200,true,false,false), "bleeding blocks sleep")
	check(s.bandage() and not s.bandage(), "real treatment")
	for i in range(100):
		check(s.step(Session.Activity.SLEEP,200,true,false,false), "sleep")
	check(s.snapshot()["needs"]["energy"] == Needs.LIMIT and actors.actor_view(1)["health"] == 70, "sleep without free HP")
	check(s.step_world(Session.Activity.REST,7,true,false,false), "real climate model")
	var saved: Dictionary = s.snapshot()
	check(saved["supplies"]["pack"]["counts"].is_empty(), "consumed supplies")
	clock.set_paused(true)
	check(not s.step(0,200,true,false,false) and not s.take(1,"food",1) and s.snapshot().is_empty(), "pause")
	clock.set_paused(false)
	check(s.snapshot() == saved, "pause no mutation")
	# Fresh matching world objects staged, rather than rewinding live world.
	var next_clock = Clock.new()
	var next_actors = Registry.new()
	check(next_clock.restore(saved["clock"]) and next_actors.configure([2,3,4,5],10000,7) and next_actors.restore(saved["registry"]) and next_actors.bind_player(1,true), "world staged")
	var g: Dictionary = setup(next_clock,next_actors)
	var loaded = g["session"]
	var before: Dictionary = loaded.snapshot()
	for key in ["clock","registry","supplies","needs","injuries","exposure"]:
		var bad: Dictionary = saved.duplicate(true)
		bad[key]["schema"] = 99
		check(not loaded.restore(bad) and loaded.snapshot() == before, "invalid section atomic " + key)
	var bad: Dictionary = saved.duplicate(true)
	bad["supplies"]["containers"][1]["pixel"] = Vector2i(33,32)
	check(not loaded.restore(bad) and loaded.snapshot() == before, "topology mismatch")
	bad = saved.duplicate(true)
	bad["supplies"]["containers"][1]["inventory"]["counts"]["cloth"] = 999
	check(not loaded.restore(bad) and loaded.snapshot() == before, "late invalid container atomic")
	bad = saved.duplicate(true)
	bad["injuries"]["observed_hp"] = 100
	check(not loaded.restore(bad) and loaded.snapshot() == before, "HP mismatch")
	check(loaded.restore(saved) and loaded.snapshot() == saved, "complete checkpoint")
	check(g["supplies"].snapshot() == before["supplies"], "external topology untouched")
	var detached: Dictionary = loaded.snapshot()
	detached["supplies"]["containers"][0]["inventory"]["counts"]["food"] = 999
	check(loaded.snapshot() == saved, "detached nested state")
	check(s.step_world(Session.Activity.WALK,7,true,false,false) and loaded.step_world(Session.Activity.WALK,7,true,false,false) and s.snapshot() == loaded.snapshot(), "deterministic continuation")
	check(not loaded.restore(saved), "stale world checkpoint rejected")
	check(next_actors.mark_dead(1) and loaded.snapshot().is_empty() and not loaded.step(0,200,true,false,false), "dead cannot overwrite live checkpoint")
	print("OZ_SURVIVAL_SESSION_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SURVIVAL_SESSION_PASS")
	quit(0 if failures == 0 else 1)
