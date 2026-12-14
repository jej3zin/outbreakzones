extends RefCounted
## Conservative, bounded perception in the fictional DEV map.
const Movement = preload("res://outbreak/civilian_movement.gd")
const MAX_RANGE: int = 256

static func valid_position(pixel: Vector2i, floor: int) -> bool:
	return Movement.in_world(pixel) and Movement.walkable(pixel, floor)

static func can_sense(origin: Vector2i, origin_floor: int, target: Vector2i, target_floor: int, radius: int) -> bool:
	if radius < 0 or radius > MAX_RANGE or origin_floor != target_floor:
		return false
	if not valid_position(origin, origin_floor) or not valid_position(target, target_floor):
		return false
	var delta := target - origin
	if delta.length_squared() > radius * radius:
		return false
	# Sample a bounded line using the existing conservative foot-clearance geometry.
	# Static walls block both cues in this initial prototype.
	var steps: int = maxi(absi(delta.x), absi(delta.y))
	for i in range(1, steps):
		var sample := origin + Vector2i(roundi(float(delta.x) * i / steps), roundi(float(delta.y) * i / steps))
		if not Movement.walkable(sample, origin_floor):
			return false
	return true
