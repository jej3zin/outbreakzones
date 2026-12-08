extends RefCounted
const Terrain = preload("res://world/terrain.gd")

static func positions() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for y in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
		for column in range(Terrain.MAX_CHUNK - Terrain.MIN_CHUNK + 1):
			var x := Terrain.MIN_CHUNK + column if posmod(y - Terrain.MIN_CHUNK, 2) == 0 else Terrain.MAX_CHUNK - column
			points.append(Vector2(Vector2i(x,y) * Terrain.CHUNK_SIZE) + Vector2(16,16))
	return points
