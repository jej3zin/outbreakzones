extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Clock = preload("res://core/world_clock.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	var r = Registry.new()
	var g = Regions.new()
	var clock = Clock.new()
	check(Checkpoint.capture(r, g, clock).is_empty(), "unconfigured capture")
	check(r.configure([2, 3, 4, 5], 10000, 7) and r.configure_combat(8, 20, 30, 4), "registry policy")
	check(g.configure(r, 50, 40, 30, 80), "regions policy")
	r.sync_active(Vector2i.ZERO)
	var z: int = r.spawn_at(Vector2i(32, 32))
	var civilian: int = r.spawn_at(Vector2i(36, 32))
	var pending: int = r.spawn(Vector2i(3, 3))
	var dead: int = r.spawn(Vector2i.ZERO, 1)
	r.expose(z)
	r.advance_ticks(14)
	r.attack(z, civilian)
	r.expose(pending)
	r.advance_ticks(1)
	r.mark_dead(dead)
	r.set_threat(civilian, true)
	g.set_conditions(Vector2i.ZERO, 20, 20)
	g.refresh()
	g.refresh()
	clock.advance_ticks(108001)
	clock.set_paused(true)
	var saved: Dictionary = Checkpoint.capture(r, g, clock)
	var loaded: Dictionary = Checkpoint.restore(saved)
	check(not loaded.is_empty(), "restore complete session")
	if loaded.is_empty():
		quit(1)
		return
	var nr = loaded["registry"]
	var ng = loaded["regions"]
	var nc = loaded["clock"]
	check(Checkpoint.capture(nr, ng, nc) == saved, "exact round trip")
	check(nr.entity(z) == r.entity(z) and nr.entity(civilian)["health"] == 70, "life and combat preserved")
	check(nr.entity(z)["cooldown"] == 3 and nr.entity(dead)["state"] == Registry.State.DEAD, "cooldown and dead preserved")
	check(nr.entity(pending) == r.entity(pending) and nc.is_paused() and nc.snapshot() == clock.snapshot(), "pending RNG and paused clock")
	check(ng.region(Vector2i.ZERO) == g.region(Vector2i.ZERO), "derived counts restored without era advance")
	check(nr.active_ids() == r.active_ids(), "active view")
	check(nr.spawn(Vector2i.ZERO) == 5 and r.count() == 4, "next identity and separate objects")
	nr.advance_ticks(1)
	r.advance_ticks(1)
	check(nr.entity(pending) == r.entity(pending), "continued infection deterministic")
	var before: Dictionary = r.snapshot()
	var bad: Dictionary = before.duplicate(true)
	bad["entities"][1]["id"] = 1
	check(not r.restore(bad) and r.snapshot() == before, "duplicate ID rejected atomically")
	bad = before.duplicate(true)
	bad["entities"][0]["chunk"] = Vector2i(3, 3)
	check(not r.restore(bad) and r.snapshot() == before, "chunk mismatch")
	bad = before.duplicate(true)
	bad["entities"][0]["health"] = 0
	check(not r.restore(bad) and r.snapshot() == before, "living zero health rejected")
	bad = before.duplicate(true)
	bad["entities"][3]["cooldown"] = 1
	check(not r.restore(bad) and r.snapshot() == before, "dead cooldown rejected")
	bad = before.duplicate(true)
	bad["entities"][0]["state"] = Registry.State.ROUTINE
	check(not r.restore(bad) and r.snapshot() == before, "infection consistency")
	bad = before.duplicate(true)
	bad["entities"][2]["infection"]["rng_state"] = 0
	check(not r.restore(bad) and r.snapshot() == before, "invalid RNG")
	bad = before.duplicate(true)
	bad["next_id"] = 999
	check(not r.restore(bad) and r.snapshot() == before, "invalid next ID")
	bad = before.duplicate(true)
	bad["entities"][0]["pixel"] = Vector2i(99999, 0)
	check(not r.restore(bad) and r.snapshot() == before, "invalid position")
	bad = before.duplicate(true)
	bad["combat"][0] = 9
	check(not r.restore(bad) and r.snapshot() == before, "policy mismatch")
	var regional_before: Dictionary = g.snapshot()
	var regional_bad: Dictionary = regional_before.duplicate(true)
	regional_bad["regions"][1]["chunk"] = regional_bad["regions"][0]["chunk"]
	check(not g.restore(regional_bad) and g.snapshot() == regional_before, "duplicate region rejected")
	regional_bad = regional_before.duplicate(true)
	regional_bad["regions"][0]["era"] = 9
	check(not g.restore(regional_bad) and g.snapshot() == regional_before, "invalid era")
	var bad_session: Dictionary = saved.duplicate(true)
	bad_session["clock"]["tick_of_day"] = 108000
	check(Checkpoint.restore(bad_session).is_empty() and r.snapshot() == before, "whole session fails without mutation")
	bad_session = saved.duplicate(true)
	bad_session["schema"] = 2
	check(Checkpoint.restore(bad_session).is_empty(), "unknown schema")
	bad_session = saved.duplicate(true)
	bad_session["registry"]["entities"][0]["infection"]["durations"][0] = 999
	check(Checkpoint.restore(bad_session).is_empty(), "invalid nested policy")
	check(saved["registry"]["entities"][0]["infection"]["durations"][0] == 2, "snapshot alias safe")
	print("OZ_CHECKPOINT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
