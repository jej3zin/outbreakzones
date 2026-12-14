extends SceneTree
const Brain = preload("res://outbreak/infected_brain.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
const Layout = preload("res://world/building_layout.gd")
const Clock = preload("res://core/world_clock.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	var brain = Brain.new()
	check(brain.intent().is_empty() and not brain.wake() and not brain.advance_ticks(), "unconfigured rejected")
	check(not brain.configure(257, 100, 8, 3) and not brain.configure(80, 100, 81, 3), "range bounds")
	check(not brain.configure(80, 100, 8, 0) and not brain.configure(80.0, 100, 8, 3), "invalid policy")
	check(brain.configure(80, 100, 8, 3) and not brain.configure(1, 1, 1, 1), "immutable policy")
	var p := Vector2i(32, 32)
	var near := Vector2i(38, 32)
	var far := Vector2i(72, 32)
	var sound_only := Vector2i(122, 32)
	check(brain.intent()["state"] == Brain.State.DORMANT, "initial dormant")
	check(brain.observe(p, 0, far, 0, false, false) and brain.intent()["state"] == Brain.State.DORMANT, "no stimulus")
	check(brain.observe(p, 0, sound_only, 0, true, true) and brain.intent()["state"] == Brain.State.INVESTIGATE, "hearing outside vision")
	check(brain.intent()["target"] == sound_only, "heard position retained")
	check(brain.observe(p, 0, far, 0, true, false) and brain.intent()["state"] == Brain.State.CHASE, "visual chase")
	check(brain.observe(p, 0, near, 0, false, true) and brain.intent()["state"] == Brain.State.INVESTIGATE, "sound cannot grant attack intent")
	check(brain.observe(p, 0, near, 0, true, true) and brain.intent()["state"] == Brain.State.ATTACK, "close visual attack intent")
	var before: Dictionary = brain.intent()
	check(not brain.observe(p, 0, Vector2i(99999, 0), 0, true, true) and brain.intent() == before, "invalid observation atomic")
	check(brain.observe(p, 0, far, 0, false, false) and brain.intent()["state"] == Brain.State.LOST, "loss of contact")
	check(brain.intent()["target"] == near, "unseen target cannot update memory")
	check(brain.advance_ticks(1) and brain.intent()["memory_remaining"] == 2, "memory counts down")
	check(brain.lose_contact() and brain.intent()["memory_remaining"] == 2, "repeated loss cannot refresh")
	before = brain.intent()
	check(not brain.advance_ticks(-1) and not brain.advance_ticks(0.5) and not brain.advance_ticks(Clock.MAX_BATCH + 1) and brain.intent() == before, "invalid ticks atomic")
	check(brain.advance_ticks(2) and brain.intent()["state"] == Brain.State.PATROL and not brain.intent()["has_target"], "memory expires")
	check(brain.observe(p, 0, far, 0, true, false) and brain.intent()["state"] == Brain.State.CHASE, "reacquire")
	check(brain.lose_contact() and brain.advance_ticks(3) and brain.intent()["target"] == Vector2i.ZERO, "forget position")
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var inside := origin + Vector2i(30, 18)
	var outside := origin + Vector2i(30, -10)
	check(not Sense.can_sense(inside, 0, outside, 0, 80), "wall blocks sight")
	check(brain.observe(inside, 0, outside, 0, true, true) and brain.intent()["state"] == Brain.State.PATROL, "wall blocks both cues")
	var doorway := origin + Vector2i(96, 138)
	var street := origin + Vector2i(96, 172)
	check(Sense.can_sense(doorway, 0, street, 0, 80), "open ground doorway")
	check(not Sense.can_sense(doorway, 1, doorway, 0, 80), "separate floors")
	check(Sense.can_sense(doorway, 1, origin + Vector2i(96, 112), 1, 80), "upper same floor")
	check(not Sense.can_sense(p, 0, far, 0, 39) and Sense.can_sense(p, 0, far, 0, 40), "inclusive range boundary")
	check(not Sense.can_sense(p, 0, far, 0, 257) and not Sense.can_sense(p, 0, far, 0, -1), "invalid radius")
	check(not Sense.can_sense(Vector2i(99999, 0), 0, p, 0, 80), "out of map")
	var other = Brain.new()
	check(other.configure(80, 100, 8, 3) and other.wake() and other.intent()["state"] == Brain.State.PATROL and not other.wake(), "explicit wake")
	print("OZ_INFECTED_AI_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_INFECTED_AI_PASS")
	quit(0 if failures == 0 else 1)
