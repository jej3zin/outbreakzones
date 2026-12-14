extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Layout = preload("res://world/building_layout.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func make_registry():
	var r = Registry.new()
	check(r.configure([1, 1, 1, 1], 10000, 7), "infection policy")
	r.sync_active(Vector2i.ZERO)
	return r

func _initialize() -> void:
	var r = make_registry()
	var a: int = r.spawn_at(Vector2i(32, 32))
	var b: int = r.spawn_at(Vector2i(37, 32))
	var c: int = r.spawn_at(Vector2i(52, 32))
	r.expose(a)
	r.advance_ticks(4)
	check(r.entity(a)["health"] == 100 and r.entity(b)["health"] == 100, "initial health")
	check(not r.attack(a, b), "disabled by default")
	check(not r.configure_combat(0, 40, 30, 3) and not r.configure_combat(5, 101, 30, 3) and not r.configure_combat(5, 40, 30, 0), "reject invalid policy")
	check(r.configure_combat(5, 40, 30, 3) and not r.configure_combat(6, 40, 30, 3), "explicit immutable policy")
	var before: Dictionary = r.entity(a)
	check(not r.attack(a, a) and not r.attack(a, c) and not r.attack(a, 999) and not r.attack(b, c) and r.entity(a) == before, "invalid attacks atomic")
	check(r.attack(a, b) and r.entity(b)["health"] == 70 and r.entity(a)["cooldown"] == 3, "infected damage")
	check(not r.attack(a, b) and r.entity(b)["health"] == 70, "cooldown")
	check(r.attack(b, a) and r.entity(a)["health"] == 60, "civilian counterattack")
	check(r.advance_ticks(2) and r.entity(a)["cooldown"] == 1 and not r.attack(a, b), "partial cooldown")
	check(r.advance_ticks(1) and r.attack(a, b) and r.entity(b)["health"] == 40, "cooldown expires")
	check(r.attack(b, a) and r.entity(a)["health"] == 20, "second counterattack")
	r.advance_ticks(3)
	check(r.attack(b, a) and r.entity(a)["health"] == 0 and r.entity(a)["state"] == Registry.State.DEAD, "lethal hit")
	var dead: Dictionary = r.entity(a)
	check(not r.attack(a, b) and not r.attack(b, a) and not r.mark_dead(a) and r.entity(a) == dead, "death terminal")
	r.advance_ticks(30)
	check(r.entity(a) == dead and not r.active_ids().has(a), "dead frozen and excluded")

	var w = make_registry()
	w.configure_combat(80, 20, 20, 3)
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var inside: int = w.spawn_at(origin + Vector2i(30, 18))
	var outside: int = w.spawn_at(origin + Vector2i(30, -10))
	var upper: int = w.spawn_at(origin + Vector2i(30, 18), 1)
	w.expose(inside)
	w.advance_ticks(4)
	check(inside > 0 and outside > 0 and upper > 0, "valid geometry fixture")
	check(not w.attack(inside, outside) and not w.attack(inside, upper), "wall and floor reject hit")
	check(w.entity(outside)["health"] == 100 and w.entity(upper)["health"] == 100 and w.entity(inside)["cooldown"] == 0, "blocked hit atomic")
	w.sync_active(Vector2i(3, 3))
	check(not w.attack(inside, outside), "offscreen combat rejected")

	var v = make_registry()
	v.configure_combat(5, 20, 60, 2)
	var z: int = v.spawn_at(Vector2i(32, 32))
	var target: int = v.spawn_at(Vector2i(35, 32))
	v.expose(z)
	v.advance_ticks(4)
	var ai = Controller.new()
	check(ai.configure(v, 80, 100, 5, 3), "controller configured")
	check(ai.resolve_attacks().is_empty(), "no unresolved cycle")
	check(ai.step() and v.entity(target)["health"] == 100, "decision alone no damage")
	check(ai.resolve_attacks() == [z] and v.entity(target)["health"] == 40, "resolve explicit attack intent")
	v.advance_ticks(2)
	check(ai.resolve_attacks().is_empty() and v.entity(target)["health"] == 40, "same cycle cannot replay")
	check(ai.step() and ai.resolve_attacks() == [z] and v.entity(target)["health"] == 0, "second cycle lethal")
	check(v.entity(target)["state"] == Registry.State.DEAD and ai.step() and ai.resolve_attacks().is_empty(), "dead target excluded")

	var stale = make_registry()
	stale.configure_combat(5, 20, 60, 2)
	var iz: int = stale.spawn_at(Vector2i(32, 32))
	var it: int = stale.spawn_at(Vector2i(35, 32))
	stale.expose(iz)
	stale.advance_ticks(4)
	var sc = Controller.new()
	sc.configure(stale, 80, 100, 5, 3)
	check(sc.step() and stale.move_step(it, Vector2i(8, 0)), "target moves after decision")
	check(sc.resolve_attacks().is_empty() and stale.entity(it)["health"] == 100 and stale.entity(iz)["cooldown"] == 0, "stale target revalidated")
	print("OZ_COMBAT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_COMBAT_PASS")
	quit(0 if failures == 0 else 1)
