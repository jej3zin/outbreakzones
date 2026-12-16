extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Climate = preload("res://world/climate.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Topology = preload("res://survival/play_checkpoint.gd")
const Session = preload("res://survival/session.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func fixture(day: int, tick: int) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	check(clock.restore({"schema":1,"day_index":day,"tick_of_day":tick}), "clock")
	check(actors.configure([2,3,4,5],10000,7) and actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1), "actor")
	var session: RefCounted = Topology.build(clock,actors)
	check(session != null, "session")
	return {"clock":clock,"actors":actors,"session":session}

func direct(f: Dictionary, activity: int, seed: int, sheltered: bool, wet: bool, threatened: bool) -> bool:
	var clock: RefCounted = f["clock"]
	var sample: Dictionary = Climate.sample(clock.day_index(),clock.second_of_day(),seed)
	return f["session"].step(activity,int(sample["temperature_c"])*10,sheltered,wet or (not sheltered and sample["weather"] == Climate.Weather.RAIN),threatened)

func equivalent(day: int, tick: int) -> void:
	var a: Dictionary = fixture(day,tick)
	var b: Dictionary = fixture(day,tick)
	for i in range(32):
		var seed: int = 7 if i < 12 or i >= 24 else 113
		var sheltered: bool = i % 3 == 0
		var wet: bool = i % 4 == 0
		var threatened: bool = i % 5 == 0
		var activity: int = Session.Activity.WALK if i % 2 == 0 else Session.Activity.REST
		check(a["session"].step_world(activity,seed,sheltered,wet,threatened) and direct(b,activity,seed,sheltered,wet,threatened), "valid step")
		check(a["session"].snapshot() == b["session"].snapshot(), "exact state and clock")
		if i == 15:
			var saved: Dictionary = a["session"].snapshot()
			check(a["session"].restore(saved) and a["session"].snapshot() == saved, "cache invalidated on restore")
	var before: Dictionary = a["session"].snapshot()
	a["clock"].set_paused(true)
	check(not a["session"].step_world(Session.Activity.REST,999,true,false,false), "paused cache query rejected")
	a["clock"].set_paused(false)
	check(a["session"].snapshot() == before, "pause preserves domain")
	check(a["actors"].apply_survival_damage(1,10) and not a["session"].can_sprint() and a["session"].snapshot().is_empty(), "scalar HP mismatch guard")
	check(a["session"].observe_hit(), "observed hit re-aligns")

func _initialize() -> void:
	equivalent(0,17990)
	equivalent(89,107990)
	equivalent(364,107990)
	equivalent(365,0)
	# Informational microbenchmark only; no hardware-dependent CI threshold.
	# Same inputs, clock and initial state; compares cached climate vs direct
	# sampling on the optimized session, not against an older commit.
	var a: Dictionary = fixture(0,36000)
	var b: Dictionary = fixture(0,36000)
	var n: int = 12000
	var start: int = Time.get_ticks_usec()
	var ok: bool = true
	for i in range(n):
		if not a["session"].step_world(Session.Activity.REST,7,true,false,false):
			ok = false
			break
	var cached_us: int = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for i in range(n):
		if not direct(b,Session.Activity.REST,7,true,false,false):
			ok = false
			break
	var direct_us: int = Time.get_ticks_usec()-start
	check(ok and a["session"].snapshot() == b["session"].snapshot(), "benchmark equivalent")
	print("OZ_SURVIVAL_CPU_BASELINE ",JSON.stringify({"ticks":n,"cached_us":cached_us,"direct_us":direct_us,"scope":"headless session, climate cache comparison only"}))
	print("OZ_SURVIVAL_HOTPATH_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SURVIVAL_HOTPATH_PASS")
	quit(0 if failures == 0 else 1)
