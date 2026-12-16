extends RefCounted
## Static DEV collision contract for integer foot positions; no physics scene required.
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const RADIUS: int = 4
const MAX_STEP: int = 8

static func in_world(pixel: Vector2i) -> bool:
	return pixel.x >= Terrain.MIN_PIXEL and pixel.y >= Terrain.MIN_PIXEL and pixel.x < Terrain.MAX_PIXEL and pixel.y < Terrain.MAX_PIXEL

static func walkable(pixel: Vector2i, floor: int) -> bool:
	if floor < 0 or floor > 1 or not in_world(pixel - Vector2i(RADIUS, RADIUS)) or not in_world(pixel + Vector2i(RADIUS, RADIUS)):
		return false
	var chunk := Terrain.chunk_at(Vector2(pixel))
	# All walls lie inside the fixed building envelope of this chunk.
	# Ground footprints strictly outside the closed, expanded envelope cannot
	# touch any wall, including on lots without a building. Boundary contact
	# and upper floors still use the original exact checks.
	if floor == 0:
		var local_ground := pixel - chunk * Terrain.CHUNK_SIZE - Layout.OFFSET
		if local_ground.x < -RADIUS or local_ground.y < -RADIUS or local_ground.x > Layout.SIZE.x + RADIUS or local_ground.y > Layout.SIZE.y + RADIUS:
			return true
	var descriptor := Layout.descriptor(chunk)
	if descriptor.is_empty():
		return floor == 0
	var local := Vector2(pixel - Vector2i(descriptor["origin"]))
	if floor == 1 and not Layout.upper_position_valid(local):
		return false
	var footprint := Rect2(local - Vector2(RADIUS, RADIUS), Vector2(2 * RADIUS, 2 * RADIUS))
	for wall in Layout.wall_rects():
		if wall.intersects(footprint, true):
			return false
	if floor == 1 and Rect2(72, 148, 48, 12).intersects(footprint, true):
		return false
	return true

static func can_step(origin: Vector2i, delta: Vector2i, floor: int) -> bool:
	if not walkable(origin, floor):
		return false
	# Check components before arithmetic to bound work and reject diagonal jumps.
	if absi(delta.x) > MAX_STEP or absi(delta.y) > MAX_STEP or (delta.x != 0 and delta.y != 0):
		return false
	var length: int = absi(delta.x) + absi(delta.y)
	var unit := Vector2i(signi(delta.x), signi(delta.y))
	for i in range(1, length + 1):
		if not walkable(origin + unit * i, floor):
			return false
	return true

static func best_cardinal_step(pixel: Vector2i, floor: int, target: Vector2i, flee: bool = false) -> Vector2i:
	# Same ordered greedy selection. Only a strictly better score can replace
	# the current best, so testing collision for inferior candidates is redundant.
	var best := Vector2i.ZERO
	var score: int = (pixel - target).length_squared()
	for direction in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var delta: Vector2i = direction
		var candidate: int = (pixel + delta - target).length_squared()
		if (flee and candidate <= score) or (not flee and candidate >= score):
			continue
		if not can_step(pixel, delta, floor):
			continue
		best = delta
		score = candidate
	return best
