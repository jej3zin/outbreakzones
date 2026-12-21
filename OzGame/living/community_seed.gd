extends RefCounted
## L01 deterministic test world: two independent communities, shared actor
## IDs and shared base/stock authority. Only invoked when creating a new world.
const Terrain = preload("res://world/terrain.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const CHUNKS := [Vector2i(-2,-2),Vector2i(1,1)]

static func initialize(actors: RefCounted,bases: RefCounted,farm: RefCounted,upkeep: RefCounted) -> bool:
	if not bases.independent_ids().is_empty():
		push_error("Living world seed failed at duplicate generation")
		return false
	var board: RefCounted = farm.planting_orders()
	if board == null:
		return false
	for chunk in CHUNKS:
		var origin: Vector2i = chunk*Terrain.CHUNK_TILES
		var bounds := Rect2i(origin,Vector2i(3,3))
		var ids: Array[int] = []
		for cell in [origin+Vector2i(1,0),origin+Vector2i(0,1),origin+Vector2i(1,1)]:
			var pixel: Vector2i = cell*Terrain.TILE_SIZE+Vector2i.ONE*(Terrain.TILE_SIZE/2)
			if not Movement.walkable(pixel,0):
				push_error("Living world seed failed at terrain")
				return false
			var id: int = actors.spawn_at(pixel,0)
			if id == 0:
				push_error("Living world seed failed at spawn")
				return false
			ids.append(id)
		var base: int = bases.create_independent(bounds,ids[0])
		if base == 0:
			push_error("Living world seed failed at claim")
			return false
		for id in ids:
			if not board.enroll_independent(base,id):
				push_error("Living world seed failed at membership")
				return false
		if not upkeep.initialize_independent(base):
			push_error("Living world seed failed at stock")
			return false
	return true
