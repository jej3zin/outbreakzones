extends SceneTree
const Clock = preload("res://core/world_clock.gd")
var _failures: int = 0
var _checks: int = 0

func check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	var clock = Clock.new()
	check(clock.day_index() == 0 and clock.time_text() == "00:00", "initial state")
	check(clock.advance_ticks(4500) and clock.time_text() == "01:00", "75 real seconds = 1 game hour")
	check(clock.advance_ticks(103500) and clock.day_index() == 1 and clock.tick_of_day() == 0, "30 real minutes = 1 day")
	check(clock.advance_ticks(108001) and clock.day_index() == 2 and clock.tick_of_day() == 1, "rollover with remainder")
	clock.set_paused(true)
	check(clock.advance_ticks(100) and clock.tick_of_day() == 1, "pause freezes time")
	clock.set_paused(false)
	check(clock.advance_ticks() and clock.tick_of_day() == 2, "resume")
	var before: Dictionary = clock.snapshot()
	check(not clock.advance_ticks(-1) and clock.snapshot() == before, "negative advance is atomic")
	check(not clock.advance_ticks(Clock.MAX_BATCH + 1) and clock.snapshot() == before, "reject excessive batch")
	var restored = Clock.new()
	check(restored.restore(before) and restored.snapshot() == before, "snapshot round trip")
	check(not restored.restore({"schema": 1, "day_index": 0, "tick_of_day": 108000}) and restored.snapshot() == before, "reject invalid tick atomically")
	check(not restored.restore({"schema": 2, "day_index": 0, "tick_of_day": 0}), "reject unknown schema")
	check(not restored.restore({"schema": 1, "day_index": 0.5, "tick_of_day": 0}), "reject non-integer state")
	check(restored.restore({"schema": 1, "day_index": Clock.MAX_DAY_INDEX, "tick_of_day": 107999}), "valid maximum state")
	var limit: Dictionary = restored.snapshot()
	check(not restored.advance_ticks() and restored.snapshot() == limit, "overflow does not mutate")
	var batched = Clock.new()
	var stepped = Clock.new()
	batched.advance_ticks(3600)
	for i in range(3600):
		stepped.advance_ticks()
	check(batched.snapshot() == stepped.snapshot(), "batch equals individual ticks")
	print("OZ_CLOCK_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_CLOCK_PASS")
	quit(0 if _failures == 0 else 1)
