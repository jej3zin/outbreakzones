extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Exposure = preload("res://survival/exposure.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + description)

func fixture(day: int = 0, tick: int = 0) -> Dictionary:
	var clock = Clock.new()
	check(clock.restore({"schema":1,"day_index":day,"tick_of_day":tick}), "clock")
	var actors = Registry.new()
	check(actors.configure([2,3,4,5],10000,7), "actor policy")
	check(actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1), "player")
	var exposure = Exposure.new()
	check(exposure.configure(clock,actors), "exposure")
	return {"clock":clock,"actors":actors,"exposure":exposure}

func _initialize() -> void:
	var f: Dictionary = fixture()
	var clock = f["clock"]
	var actors = f["actors"]
	var exposure = f["exposure"]
	var empty = Exposure.new()
	check(not empty.sync(200,true,false,false) and not empty.can_sprint() and empty.snapshot().is_empty(), "unconfigured")
	check(not empty.configure(null,actors) and not exposure.configure(clock,actors), "invalid and immutable binding")
	var initial: Dictionary = exposure.snapshot()
	check(initial["body"] == Exposure.NEUTRAL and initial["sanity"] == Exposure.LIMIT and exposure.can_sprint(), "initial")
	check(Exposure.thermal_target(-500,false,true) == Exposure.BODY_MIN and Exposure.thermal_target(600,false,false) == Exposure.BODY_MAX, "bounded thermal targets")
	check(Exposure.thermal_target(0,true,false) > Exposure.thermal_target(0,false,false), "shelter cold insulation")
	check(Exposure.thermal_target(600,true,false) < Exposure.thermal_target(600,false,false), "shelter heat insulation")
	check(Exposure.thermal_target(200,true,true) < Exposure.thermal_target(200,true,false), "wet persists under shelter")
	check(clock.advance_ticks(2000) and not exposure.can_sprint(), "stale clock gate")
	for invalid in [-501,601,200.0,true,"200"]:
		check(not exposure.sync(invalid,false,false,false) and exposure.snapshot() == initial, "invalid ambient atomic")
	check(not exposure.sync(200,1,false,false) and not exposure.sync(200,true,0,false) and not exposure.sync(200,true,false,1), "strict flags")
	check(exposure.snapshot() == initial, "invalid flags atomic")
	check(exposure.sync(0,false,true,true), "cold rain threat")
	var cold: Dictionary = exposure.snapshot()
	check(cold["body"] == 35000 and cold["sanity"] == Exposure.LIMIT-22000, "exact cold stress")
	check(exposure.thermal_state() == Exposure.Thermal.COLD and not exposure.can_sprint(), "cold penalty")
	check(exposure.sync(600,false,false,false) and exposure.snapshot() == cold, "same tick no duplicate")
	clock.set_paused(true)
	check(clock.advance_ticks(600) and exposure.sync(200,true,false,false) and exposure.snapshot() == cold and not exposure.can_sprint(), "pause")
	clock.set_paused(false)
	check(clock.advance_ticks(2000) and exposure.sync(200,true,false,false), "dry sheltered recovery")
	var recovery: Dictionary = exposure.snapshot()
	check(recovery["body"] == 37000 and recovery["sanity"] == cold["sanity"]+6000 and exposure.can_sprint(), "exact recovery")
	check(clock.advance_ticks(6000) and exposure.sync(600,false,false,false), "heat")
	check(exposure.snapshot()["body"] == Exposure.BODY_MAX and exposure.thermal_state() == Exposure.Thermal.HOT and not exposure.can_sprint(), "heat penalty")
	check(clock.advance_ticks(Exposure.MAX_BATCH) and exposure.sync(-500,false,true,true), "full day bounded")
	var critical: Dictionary = exposure.snapshot()
	check(critical["body"] == Exposure.BODY_MIN and critical["sanity"] == 0 and exposure.is_distressed() and not exposure.can_sprint(), "cold and sanity lower clamp")
	check(clock.advance_ticks(6000) and exposure.sync(200,false,false,false), "neutral outside")
	check(exposure.snapshot()["body"] == Exposure.NEUTRAL and exposure.snapshot()["sanity"] == 0 and not exposure.can_sprint(), "sanity independently restricts")
	check(clock.advance_ticks(Exposure.MAX_BATCH) and exposure.sync(200,true,false,false), "safe recovery saturation")
	var saved: Dictionary = exposure.snapshot()
	check(saved["body"] == Exposure.NEUTRAL and saved["sanity"] == Exposure.LIMIT and not exposure.is_distressed(), "upper clamp")
	var restored = Exposure.new()
	check(restored.configure(clock,actors), "fresh checkpoint")
	for key in saved:
		var invalid: Dictionary = saved.duplicate()
		invalid[key] = -1
		check(not restored.restore(invalid), "invalid field " + str(key))
	var invalid: Dictionary = saved.duplicate()
	invalid["body"] = Exposure.BODY_MAX+1
	check(not restored.restore(invalid), "body overflow")
	invalid = saved.duplicate()
	invalid["sanity"] = Exposure.LIMIT+1
	check(not restored.restore(invalid), "sanity overflow")
	invalid = saved.duplicate()
	invalid["sanity"] = 0.0
	check(not restored.restore(invalid), "float checkpoint")
	invalid = saved.duplicate()
	invalid["extra"] = 1
	check(not restored.restore(invalid) and restored.snapshot() == saved, "extra field atomic")
	check(restored.restore(saved) and restored.snapshot() == saved and not restored.restore(saved), "one matching restore")
	saved["body"] = 0
	check(restored.snapshot() == exposure.snapshot(), "snapshot detached")
	check(clock.advance_ticks(Exposure.MAX_BATCH+1) and not exposure.sync(200,true,false,false) and exposure.snapshot() == restored.snapshot(), "oversized batch")
	check(actors.mark_dead(1) and not exposure.sync(200,true,false,false) and not exposure.can_sprint(), "death")
	# Mixed weather intervals across midnight, split and batched exact equivalence.
	var a: Dictionary = fixture(2,Clock.TICKS_PER_DAY-100)
	var b: Dictionary = fixture(2,Clock.TICKS_PER_DAY-100)
	for sample in [[240,0,false,true,true],[120,200,true,false,false],[360,600,false,false,false]]:
		check(a["clock"].advance_ticks(sample[0]) and a["exposure"].sync(sample[1],sample[2],sample[3],sample[4]), "batch")
		for i in range(sample[0]):
			check(b["clock"].advance_ticks(1) and b["exposure"].sync(sample[1],sample[2],sample[3],sample[4]), "single")
		check(a["exposure"].snapshot() == b["exposure"].snapshot(), "partition equivalence")
	check(a["clock"].day_index() == 3, "midnight")
	var before: Dictionary = a["exposure"].snapshot()
	check(a["clock"].restore({"schema":1,"day_index":2,"tick_of_day":0}) and not a["exposure"].sync(200,true,false,false) and a["exposure"].snapshot() == before, "rewind atomic")
	print("OZ_SURVIVAL_EXPOSURE_TESTS: %d checks, %d failures" % [_checks,_failures])
	if _failures == 0:
		print("OZ_SURVIVAL_EXPOSURE_PASS")
	quit(0 if _failures == 0 else 1)
