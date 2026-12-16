extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func exhaustive(r: RefCounted, id: int, radius: int) -> int:
	var origin: Dictionary = r.entity(id)
	var selected: int = 0
	var best: int = 0
	for other in r.active_ids():
		var candidate: Dictionary = r.entity(other)
		if candidate["state"] != Registry.State.ROUTINE and candidate["state"] != Registry.State.FLEE:
			continue
		if not Sense.can_sense(origin["pixel"],origin["floor"],candidate["pixel"],candidate["floor"],radius):
			continue
		var distance: int = (Vector2i(origin["pixel"])-Vector2i(candidate["pixel"])).length_squared()
		if selected == 0 or distance < best:
			selected = other
			best = distance
	return selected

func _initialize() -> void:
	var r = Registry.new()
	r.configure([1,1,1,1],10000,7)
	var ai = Controller.new()
	ai.configure(r,120,120,8,120)
	var z: int = r.spawn_at(Vector2i(64,32))
	var first: int = r.spawn_at(Vector2i(60,32))
	r.spawn_at(Vector2i(68,32))
	r.spawn_at(Vector2i(100,32))
	r.spawn_at(Vector2i(50,32))
	r.expose(z)
	r.advance_ticks(4)
	r.sync_active(Vector2i.ZERO)
	check(exhaustive(r,z,120) == first,"stable lower ID tie")
	for i in range(20):
		var expected: int = exhaustive(r,z,120)
		check(ai.step() and ai.decision(z)["target_id"] == expected,"optimized target matches exhaustive scan")
		ai.resolve_attacks()
		if i == 0:
			r.mark_dead(first)
		if i == 5:
			r.mark_dead(3)
	print("OZ_TARGET_EQUIVALENCE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_TARGET_EQUIVALENCE_PASS")
	quit(0 if failures == 0 else 1)
