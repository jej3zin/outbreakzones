extends RefCounted
## Conservative, bounded perception in the fictional DEV map.
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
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
	if origin_floor == 0 and _clear_ground_envelope(origin, target):
		return true
	# Sample a bounded line using the existing conservative foot-clearance geometry.
	# Static walls block both cues in this initial prototype.
	var steps: int = maxi(absi(delta.x), absi(delta.y))
	for i in range(1, steps):
		var sample := origin + Vector2i(roundi(float(delta.x) * i / steps), roundi(float(delta.y) * i / steps))
		if not Movement.walkable(sample, origin_floor):
			return false
	return true

static func _clear_ground_envelope(origin: Vector2i, target: Vector2i) -> bool:
	# Endpoints already validated. Every rounded line sample lies inside their
	# inclusive axis-aligned envelope. All static walls are inside Layout.SIZE;
	# expand that rectangle by the same clearance as Movement.walkable.
	# Never shortcut upper floors, cross-chunk lines or touching envelopes.
	var chunk := Terrain.chunk_at(Vector2(origin))
	if Terrain.chunk_at(Vector2(target)) != chunk:
		return false
	var building := Layout.descriptor(chunk)
	if building.is_empty():
		return true
	var low: Vector2i = building["origin"] - Vector2i.ONE * Movement.RADIUS
	var high: Vector2i = building["origin"] + Layout.SIZE + Vector2i.ONE * Movement.RADIUS
	return maxi(origin.x,target.x) < low.x or mini(origin.x,target.x) > high.x or maxi(origin.y,target.y) < low.y or mini(origin.y,target.y) > high.y
