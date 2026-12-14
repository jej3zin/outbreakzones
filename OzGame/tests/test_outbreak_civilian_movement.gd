extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Move = preload("res://outbreak/civilian_movement.gd")
const Layout = preload("res://world/building_layout.gd")
const Terrain = preload("res://world/terrain.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	var r = Registry.new()
	check(r.configure([2, 3, 4, 5], 10000, 7), "configure")
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	check(r.spawn_at(origin + Vector2i(5, 5)) == 0, "wall spawn rejected")
	check(r.spawn_at(Vector2i(Terrain.MIN_PIXEL, 0)) == 0, "map edge footprint rejected")
	check(r.spawn_at(origin + Vector2i(96, 165), 1) == 0, "upper outside rejected")
	var wall: int = r.spawn_at(origin + Vector2i(30, 18))
	check(wall > 0, "valid interior")
	var before: Dictionary = r.entity(wall)
	check(not r.move_step(wall, Vector2i(0, -8)) and r.entity(wall) == before, "swept wall rejection atomic")
	check(not r.move_step(wall, Vector2i(9, 0)) and not r.move_step(wall, Vector2i(1, 1)) and r.entity(wall) == before, "oversized and diagonal rejected")
	var door: int = r.spawn_at(origin + Vector2i(96, 146))
	check(door > 0 and r.move_step(door, Vector2i(0, 8)) and r.move_step(door, Vector2i(0, 8)), "ground door traversable")
	check(r.entity(door)["pixel"] == origin + Vector2i(96, 162), "door destination")
	var upper: int = r.spawn_at(origin + Vector2i(96, 138), 1)
	var upper_before: Dictionary = r.entity(upper)
	check(upper > 0 and not r.move_step(upper, Vector2i(0, 8)) and r.entity(upper) == upper_before, "upper exit blocked")
	var cross: int = r.spawn_at(Vector2i(510, 32))
	check(cross > 0 and r.move_step(cross, Vector2i(4, 0)), "chunk border movement")
	check(r.entity(cross)["chunk"] == Vector2i(1, 0) and r.entity(cross)["id"] == cross, "chunk identity preserved")
	var civilian: int = r.spawn_at(Vector2i(32, 32))
	check(r.steer(civilian, Vector2i(42, 32)) and r.entity(civilian)["pixel"] == Vector2i(33, 32), "routine approaches waypoint")
	check(r.set_threat(civilian, true) and r.steer(civilian, Vector2i(42, 32)) and r.entity(civilian)["pixel"] == Vector2i(32, 32), "flee increases distance")
	check(r.set_threat(civilian, false) and r.steer(civilian, Vector2i(32, 32)) and r.entity(civilian)["pixel"] == Vector2i(32, 32), "at waypoint idle")
	check(not r.steer(civilian, Vector2i(99999, 0)), "invalid target")
	check(r.expose(civilian) and r.advance_ticks(14), "transform")
	check(not r.move_step(civilian, Vector2i.RIGHT) and not r.steer(civilian, Vector2i.ZERO), "transformed not civilian motion")
	check(r.mark_dead(cross) and not r.move_step(cross, Vector2i.RIGHT), "dead cannot move")
	check(not r.move_step(999, Vector2i.RIGHT), "unknown entity")
	check(not Move.can_step(Vector2i(Terrain.MAX_PIXEL - 6, 32), Vector2i(8, 0), 0), "world boundary")
	print("OZ_CIVILIAN_MOVEMENT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_CIVILIAN_MOVEMENT_PASS")
	quit(0 if failures == 0 else 1)
