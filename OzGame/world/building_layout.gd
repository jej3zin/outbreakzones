extends RefCounted
## Stable, deterministic building descriptors. No scene state stored here.
const Terrain = preload("res://world/terrain.gd")
const OFFSET := Vector2i(112, 112)
const SIZE := Vector2i(192, 160)
const WALL: int = 12
const DOOR_LEFT: int = 72
const DOOR_RIGHT: int = 120
const PARTITION_Y: int = 76

static func descriptor(chunk: Vector2i) -> Dictionary:
	if not Terrain.valid_chunk(chunk):
		return {}
	var kind := posmod(chunk.x * 11 + chunk.y * 17 + Terrain.SEED, 5)
	# Keep most designated parking and dirt lots free; the origin is a teaching lot.
	if chunk != Vector2i.ZERO and kind <= 1:
		return {}
	return {
		"id": "building:%d:%d:0" % [chunk.x, chunk.y],
		"chunk": chunk,
		"origin": chunk * Terrain.CHUNK_SIZE + OFFSET,
		"kind": "shop" if kind == 4 else "house"
	}

static func wall_rects() -> Array[Rect2]:
	return [
		Rect2(0, 0, SIZE.x, WALL),
		Rect2(0, WALL, WALL, SIZE.y - WALL),
		Rect2(SIZE.x - WALL, WALL, WALL, SIZE.y - WALL),
		Rect2(WALL, SIZE.y - WALL, DOOR_LEFT - WALL, WALL),
		Rect2(DOOR_RIGHT, SIZE.y - WALL, SIZE.x - WALL - DOOR_RIGHT, WALL),
		Rect2(WALL, PARTITION_Y, DOOR_LEFT - WALL, 8),
		Rect2(DOOR_RIGHT, PARTITION_Y, SIZE.x - WALL - DOOR_RIGHT, 8)
	]

static func inside(local: Vector2) -> bool:
	# Foot-center rule; the open entrance is included at the southern threshold.
	return Rect2(WALL, WALL, SIZE.x - 2 * WALL, SIZE.y - WALL).has_point(local)

# Shared geometry for the two-floor DEV prototype. Stairs are inside the south room.
static func stair_rect() -> Rect2:
	return Rect2(132, 100, 32, 32)

static func upper_position_valid(local: Vector2) -> bool:
	# The upper level is enclosed; the ground entrance is closed by a layer-4 wall.
	return inside(local) and local.y <= SIZE.y - WALL - 8
