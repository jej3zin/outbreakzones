extends RefCounted
## L01 deterministic test world: two independent communities, shared actor
## IDs and shared base/stock authority. Only invoked when creating a new world.
const Terrain = preload("res://world/terrain.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const CHUNKS := [Vector2i(0,0),Vector2i(1,1)]

static func initialize(actors: RefCounted,bases: RefCounted,farm: RefCounted,upkeep: RefCounted,site: RefCounted,supplies: Dictionary) -> bool:
	if not bases.independent_ids().is_empty():
		push_error("Living world seed failed at duplicate generation")
		return false
	var board: RefCounted = farm.planting_orders()
	if board == null:
		return false
	for chunk in CHUNKS:
		var origin: Vector2i = chunk*Terrain.CHUNK_TILES
		var farming: bool = chunk == CHUNKS[1]
		# The eastern settlement has safe soil outside the building footprint.
		# New worlds put the western community near the finite existing
		# cache network. Old schema-29 worlds keep their saved territory.
		var anchor := origin+Vector2i(10,1) if farming else origin+Vector2i(4,1)
		var bounds := Rect2i(anchor,Vector2i(4,4) if farming else Vector2i(3,3))
		var ids: Array[int] = []
		var offsets := [Vector2i(1,2),Vector2i(2,1),Vector2i(2,2)] if farming else [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]
		for offset in offsets:
			var cell: Vector2i = anchor+offset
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
		if farming and not farm.mark_independent_crop(base,Vector3i(anchor.x+3,anchor.y+2,0),"seed"):
			push_error("Living world seed failed at farm planning")
			return false
	# A pre-existing damaged barricade, not a recurring construction credit.
	# Both local and remote repairs consume the same finite wood stock.
	if not site.restore_structures({Vector3i(27,20,0):{"kind":"barricade","hp":50,"open":false}},supplies):
		push_error("Living world seed failed at worn structure")
		return false
	return true
