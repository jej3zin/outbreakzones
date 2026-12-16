extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Injuries = preload("res://survival/injuries.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + description)

func fixture(stock: int = 1) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	check(actors.configure([2,3,4,5],10000,7), "actor policy")
	check(actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1), "player")
	var supplies = Containers.new()
	check(supplies.configure(actors,5000,5000), "pack")
	var source: int = supplies.seed_container(Vector2i(32,32),0,5000,5000,{"bandage":stock})
	check(source > 0 and supplies.seal() and supplies.take(1,source,"bandage",stock), "actual bandages")
	var injuries = Injuries.new()
	check(injuries.configure(clock,actors,supplies), "injuries")
	return {"clock":clock,"actors":actors,"supplies":supplies,"injuries":injuries}

func _initialize() -> void:
	var f: Dictionary = fixture()
	var clock = f["clock"]
	var actors = f["actors"]
	var supplies = f["supplies"]
	var injuries = f["injuries"]
	var fresh = Injuries.new()
	check(not fresh.sync(true) and not fresh.bandage(1) and fresh.snapshot().is_empty(), "unconfigured")
	check(not injuries.configure(clock,actors,supplies), "immutable binding")
	var foreign: Dictionary = fixture()
	check(not fresh.configure(clock,actors,foreign["supplies"]), "foreign pack")
	var before: Dictionary = injuries.snapshot()
	var pack: Dictionary = supplies.snapshot()
	check(injuries.severity() == Injuries.Severity.NONE and injuries.can_sprint(), "healthy")
	check(not injuries.bandage(1) and not injuries.observe_hit() and injuries.snapshot() == before and supplies.snapshot() == pack, "no free treatment")
	for amount in [0,-1,101,1.0,true,"1"]:
		check(not actors.apply_survival_damage(1,amount), "invalid damage")
	check(not actors.apply_survival_damage(2,5), "nonplayer rejected")
	check(actors.apply_survival_damage(1,5) and not injuries.sync(true) and injuries.observe_hit(), "real damage observed")
	check(actors.actor_view(1)["health"] == 95 and injuries.severity() == Injuries.Severity.LIGHT and not injuries.observe_hit(), "no double HP debit or duplicate wound")
	check(actors.apply_survival_damage(1,10) and injuries.observe_hit() and injuries.severity() == Injuries.Severity.MODERATE, "moderate")
	check(actors.apply_survival_damage(1,15) and injuries.observe_hit() and injuries.severity() == Injuries.Severity.SEVERE and not injuries.can_sprint(), "severe penalty")
	check(clock.advance_ticks(199) and injuries.sync(false) and actors.actor_view(1)["health"] == 70, "fractional bleeding")
	check(clock.advance_ticks(1) and injuries.sync(false) and actors.actor_view(1)["health"] == 69, "exact HP loss")
	before = injuries.snapshot()
	check(injuries.sync(false) and injuries.snapshot() == before, "no duplicate tick")
	check(not injuries.sync(1) and not injuries.bandage(2) and supplies.snapshot() == pack, "invalid commands atomic")
	clock.set_paused(true)
	check(clock.advance_ticks(600) and injuries.sync(true) and injuries.snapshot() == before and not injuries.bandage(1), "pause")
	clock.set_paused(false)
	check(clock.advance_ticks(1) and not injuries.bandage(1) and injuries.sync(false), "stale clock blocks bandage")
	check(injuries.bandage(1) and injuries.snapshot()["bleeding"] == 0 and injuries.snapshot()["remainder"] == 0 and not supplies.pack_view(1)["counts"].has("bandage"), "real bandage consumed")
	check(not injuries.bandage(1), "no duplicate use")
	var burden: int = injuries.snapshot()["burden"]
	check(clock.advance_ticks(600) and injuries.sync(false) and injuries.snapshot()["burden"] == burden, "movement interrupts recovery")
	check(clock.advance_ticks(burden) and injuries.sync(true) and injuries.severity() == Injuries.Severity.NONE and injuries.can_sprint() and actors.actor_view(1)["health"] == 69, "rest recovery, no free HP")
	check(actors.apply_survival_damage(1,5) and injuries.observe_hit(), "new injury")
	before = injuries.snapshot()
	pack = supplies.snapshot()
	check(not injuries.bandage(1) and injuries.snapshot() == before and supplies.snapshot() == pack, "empty pack atomic")
	# Fresh checkpoint restores matching registry HP/clock, not an independent HP pool.
	var restored = Injuries.new()
	check(restored.configure(clock,actors,supplies), "restore target")
	for key in before:
		var invalid: Dictionary = before.duplicate()
		invalid[key] = -1
		check(not restored.restore(invalid), "invalid checkpoint " + str(key))
	var invalid: Dictionary = before.duplicate()
	invalid["bleeding"] = 3
	check(not restored.restore(invalid), "inconsistent bleed")
	invalid = before.duplicate()
	invalid["extra"] = 1
	check(not restored.restore(invalid), "extra field")
	check(restored.restore(before) and restored.snapshot() == before and not restored.restore(before), "exact once restore")
	before["burden"] = 0
	check(restored.snapshot() == injuries.snapshot(), "snapshot independent")
	# Batch and individual ticks, including midnight and lethal damage.
	var a: Dictionary = fixture()
	var b: Dictionary = fixture()
	for x in [a,b]:
		check(x["clock"].restore({"schema":1,"day_index":1,"tick_of_day":Clock.TICKS_PER_DAY-10}), "midnight")
		x["injuries"] = Injuries.new()
		check(x["injuries"].configure(x["clock"],x["actors"],x["supplies"]), "midnight configure")
		check(x["actors"].apply_survival_damage(1,90) and x["injuries"].observe_hit(), "critical injury")
	check(a["clock"].advance_ticks(2005) and a["injuries"].sync(false), "lethal batch")
	for i in range(2000):
		check(b["clock"].advance_ticks(1) and b["injuries"].sync(false), "single tick")
	check(a["injuries"].snapshot() == b["injuries"].snapshot(), "lethal tick partition equivalence")
	check(a["actors"].actor_view(1)["state"] == Registry.State.DEAD and not a["injuries"].bandage(1) and not a["injuries"].sync(true), "death gate")
	var c: Dictionary = fixture()
	var saved: Dictionary = c["injuries"].snapshot()
	check(c["clock"].advance_ticks(Injuries.MAX_BATCH+1) and not c["injuries"].sync(false) and c["injuries"].snapshot() == saved, "oversized batch")
	check(c["clock"].restore({"schema":1,"day_index":0,"tick_of_day":1}), "clock reset")
	check(c["injuries"].sync(false) and c["clock"].restore({"schema":1,"day_index":0,"tick_of_day":0}) and not c["injuries"].sync(false), "rewind")
	print("OZ_SURVIVAL_INJURIES_TESTS: %d checks, %d failures" % [_checks,_failures])
	if _failures == 0:
		print("OZ_SURVIVAL_INJURIES_PASS")
	quit(0 if _failures == 0 else 1)
