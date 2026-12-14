extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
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
	check(r.configure([1, 1, 1, 1], 10000, 7), "registry configured")
	r.sync_active(Vector2i.ZERO)
	return r

func _initialize() -> void:
	var r = make_registry()
	var c = Controller.new()
	check(not c.step(), "unconfigured controller")
	check(not c.configure(r, 0, 20, 5, 3), "invalid policy")
	check(c.configure(r, 80, 100, 5, 3) and not c.configure(r, 80, 100, 5, 3), "immutable policy")
	var infected: int = r.spawn_at(Vector2i(32, 32))
	var left: int = r.spawn_at(Vector2i(12, 32))
	var right: int = r.spawn_at(Vector2i(52, 32))
	check(r.expose(infected) and r.advance_ticks(4), "transform existing actor")
	check(not r.move_step(infected, Vector2i.RIGHT) and not r.move_infected_step(left, Vector2i.RIGHT), "separate movement authority")
	check(c.step() and c.brain_count() == 1, "brain created once")
	check(c.decision(infected)["target_id"] == left, "equal distance stable ID")
	check(c.decision(infected)["intent"]["state"] == Brain.State.CHASE and r.entity(infected)["pixel"] == Vector2i(31, 32), "autonomous chase step")
	check(r.entity(infected)["id"] == infected and r.count() == 3, "identity preserved")
	var before: Dictionary = r.entity(infected)
	check(not c.step(0) and not c.step(-1) and not c.step(1.5) and r.entity(infected) == before, "invalid cycle atomic")
	check(r.mark_dead(left) and c.step() and c.decision(infected)["target_id"] == right, "dead target excluded")
	for i in range(16):
		c.step()
	check(c.decision(infected)["intent"]["state"] == Brain.State.ATTACK, "close attack intent")
	check(r.entity(right)["state"] == Registry.State.ROUTINE, "no damage implemented")
	check(r.mark_dead(right) and c.step(), "lose target")
	check(c.decision(infected)["target_id"] == 0 and c.decision(infected)["intent"]["state"] == Brain.State.LOST, "last known position only")
	check(c.step(2) and c.decision(infected)["intent"]["state"] == Brain.State.PATROL, "memory expires")
	var snapshot: Dictionary = r.entity(infected)
	check(r.sync_active(Vector2i(3, 3)) and c.step() and c.decision(infected).is_empty() and r.entity(infected) == snapshot, "inactive no movement")
	check(r.sync_active(Vector2i.ZERO) and c.step() and c.brain_count() == 1, "stream back same brain")
	check(r.mark_dead(infected) and c.step() and c.brain_count() == 0, "dead brain removed")

	var w = make_registry()
	var wc = Controller.new()
	wc.configure(w, 80, 100, 5, 3)
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var a: int = w.spawn_at(origin + Vector2i(30, 18))
	var b: int = w.spawn_at(origin + Vector2i(30, -10))
	var upper: int = w.spawn_at(origin + Vector2i(30, 18), 1)
	check(a > 0 and b > 0 and upper > 0, "wall and floor fixture")
	w.expose(a)
	w.advance_ticks(4)
	check(wc.step() and wc.decision(a)["target_id"] == 0 and w.entity(a)["pixel"] == origin + Vector2i(30, 18), "wall and floor exclude targets")
	check(not w.move_infected_step(a, Vector2i(0, -8)), "infected wall collision")
	var bounded = make_registry()
	var bc = Controller.new()
	bc.configure(bounded, 80, 100, 5, 3)
	for i in range(Registry.MAX_ACTIVE + 1):
		var id: int = bounded.spawn_at(Vector2i(32, 32))
		bounded.expose(id)
	bounded.advance_ticks(4)
	check(bc.step() and bc.brain_count() == Registry.MAX_ACTIVE, "active controller budget")
	check(bc.decision(Registry.MAX_ACTIVE + 1).is_empty(), "inactive entity not evaluated")
	print("OZ_INFECTED_CONTROLLER_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_INFECTED_CONTROLLER_PASS")
	quit(0 if failures == 0 else 1)
