extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Needs = preload("res://survival/needs.gd")
const Injuries = preload("res://survival/injuries.gd")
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
	var supplies = Containers.new()
	check(supplies.configure(actors,5000,5000), "pack")
	var source: int = supplies.seed_container(Vector2i(32,32),0,5000,5000,{"bandage":1})
	check(source > 0 and supplies.seal() and supplies.take(1,source,"bandage",1), "bandage")
	var needs = Needs.new()
	var injuries = Injuries.new()
	check(needs.configure(clock,actors) and injuries.configure(clock,actors,supplies), "domains")
	return {"clock":clock,"actors":actors,"supplies":supplies,"needs":needs,"injuries":injuries}

func _initialize() -> void:
	var f: Dictionary = fixture()
	var clock = f["clock"]
	var actors = f["actors"]
	var needs = f["needs"]
	var injuries = f["injuries"]
	var supplies = f["supplies"]
	var empty = Needs.new()
	check(not empty.can_sleep(injuries) and not empty.sync_sleep(injuries), "unconfigured")
	check(needs.can_sleep(injuries) and not needs.can_sleep(null), "matching session only")
	var foreign: Dictionary = fixture()
	check(not needs.can_sleep(foreign["injuries"]) and not needs.sync_sleep(foreign["injuries"]), "foreign session")
	var foreign_clock = Clock.new()
	var wrong_time = Injuries.new()
	check(wrong_time.configure(foreign_clock,actors,supplies) and not needs.can_sleep(wrong_time), "foreign clock same registry")
	var initial: Dictionary = needs.snapshot()
	check(needs.sync_sleep(injuries) and needs.snapshot() == initial, "no time no energy")
	check(clock.advance_ticks(1200) and needs.sync(Needs.Activity.SPRINT) and injuries.sync(false), "awake sprint")
	var tired: Dictionary = needs.snapshot()
	check(tired["energy"] == Needs.LIMIT-3600 and tired["stamina"] == Needs.LIMIT-36000, "exact depletion")
	check(clock.advance_ticks(60) and not needs.sync_sleep(injuries) and needs.snapshot() == tired, "stale injuries atomic")
	check(injuries.sync(true) and not needs.can_sleep(injuries), "needs not yet synced")
	check(needs.sync(Needs.Activity.REST), "awake rest")
	var rested: Dictionary = needs.snapshot()
	check(rested["energy"] == tired["energy"]-60 and rested["stamina"] == tired["stamina"]+1200, "rest not sleep")
	check(clock.advance_ticks(300) and injuries.sync(true) and needs.sync_sleep(injuries), "sleep")
	var slept: Dictionary = needs.snapshot()
	check(slept["energy"] == rested["energy"]+1200 and slept["stamina"] == rested["stamina"]+6000, "exact sleep recovery")
	check(slept["hunger"] == rested["hunger"]+300 and slept["thirst"] == rested["thirst"]+600, "sleep still consumes time")
	check(needs.sync_sleep(injuries) and needs.snapshot() == slept, "no double recovery")
	check(needs.sync(Needs.Activity.REST) and needs.snapshot() == slept, "shared cursor")
	clock.set_paused(true)
	check(clock.advance_ticks(600) and not needs.can_sleep(injuries) and not needs.sync_sleep(injuries) and needs.snapshot() == slept, "pause")
	clock.set_paused(false)
	check(actors.apply_survival_damage(1,10), "new hit")
	check(not needs.can_sleep(injuries) and not needs.sync_sleep(injuries), "unobserved hit")
	check(injuries.observe_hit() and not needs.can_sleep(injuries), "bleeding interrupts sleep")
	check(clock.advance_ticks(60) and injuries.sync(true), "bleeding tick")
	check(not needs.sync_sleep(injuries) and needs.snapshot() == slept, "no recovery while bleeding")
	check(injuries.bandage(1), "real treatment")
	check(not needs.sync_sleep(injuries) and needs.snapshot() == slept, "treatment cannot retroactively credit sleep")
	check(needs.sync(Needs.Activity.REST) and needs.can_sleep(injuries), "awake fallback after treatment")
	var burden: int = injuries.snapshot()["burden"]
	var hp: int = actors.actor_view(1)["health"]
	check(clock.advance_ticks(600) and injuries.sync(true) and needs.sync_sleep(injuries), "treated sleep")
	check(injuries.snapshot()["burden"] == burden-600 and actors.actor_view(1)["health"] == hp, "wounds recover without HP mint")
	check(clock.advance_ticks(Needs.MAX_BATCH) and injuries.sync(true) and needs.sync_sleep(injuries), "full-day sleep domain bound")
	var full: Dictionary = needs.snapshot()
	check(full["energy"] == Needs.LIMIT and full["stamina"] == Needs.LIMIT and full["hunger"] == Needs.LIMIT and full["thirst"] == Needs.LIMIT, "clamps")
	var restored = Needs.new()
	check(restored.configure(clock,actors) and restored.restore(full) and restored.snapshot() == full, "existing checkpoint schema")
	check(clock.advance_ticks(Needs.MAX_BATCH+1) and not needs.sync_sleep(injuries) and needs.snapshot() == full, "oversized batch")
	check(actors.mark_dead(1) and not needs.can_sleep(injuries) and not needs.sync_sleep(injuries), "death")
	# Equivalent actual activity across midnight, mixed sleep and wake.
	var a: Dictionary = fixture(3,Clock.TICKS_PER_DAY-700)
	var b: Dictionary = fixture(3,Clock.TICKS_PER_DAY-700)
	for x in [a,b]:
		check(x["clock"].advance_ticks(500) and x["injuries"].sync(false) and x["needs"].sync(Needs.Activity.SPRINT), "drain")
	check(a["clock"].advance_ticks(360) and a["injuries"].sync(true) and a["needs"].sync_sleep(a["injuries"]), "sleep batch")
	for i in range(360):
		check(b["clock"].advance_ticks(1) and b["injuries"].sync(true) and b["needs"].sync_sleep(b["injuries"]), "sleep tick")
	check(a["needs"].snapshot() == b["needs"].snapshot() and a["clock"].day_index() == 4, "partition equivalence")
	check(a["clock"].advance_ticks(30) and a["injuries"].sync(false) and a["needs"].sync(Needs.Activity.WALK), "wake to movement")
	check(b["clock"].advance_ticks(30) and b["injuries"].sync(false) and b["needs"].sync(Needs.Activity.WALK), "wake comparison")
	check(a["needs"].snapshot() == b["needs"].snapshot(), "wake equivalence")
	var before: Dictionary = a["needs"].snapshot()
	check(a["clock"].restore({"schema":1,"day_index":3,"tick_of_day":0}) and not a["needs"].sync_sleep(a["injuries"]) and a["needs"].snapshot() == before, "rewind rejected")
	print("OZ_SURVIVAL_SLEEP_TESTS: %d checks, %d failures" % [_checks,_failures])
	if _failures == 0:
		print("OZ_SURVIVAL_SLEEP_PASS")
	quit(0 if _failures == 0 else 1)
