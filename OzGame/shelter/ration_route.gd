extends RefCounted
## Stateless bounded deterministic route. At most one legal cardinal step
## each scheduler cycle; no persistent navigation cache to lose on reload.
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
const DIRECTIONS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const ACCESS: int = 32
const FORAGE_MARGIN: int = 128
const EXPEDITION_MARGIN: int = 448
const RETURN_MARGIN: int = 640
const MAX_EXPANSIONS: int = 160

static func cell(pixel: Vector2i) -> Vector3i:
	return Vector3i(floori(float(pixel.x)/Terrain.TILE_SIZE),floori(float(pixel.y)/Terrain.TILE_SIZE),0)

static func bounds_pixels(bounds: Rect2i) -> Rect2i:
	return Rect2i(bounds.position*Terrain.TILE_SIZE,bounds.size*Terrain.TILE_SIZE)

static func _allowed(point: Vector2i,limit: Rect2i,bases: RefCounted,base: int) -> bool:
	if not limit.has_point(point):
		return false
	var owner: int = bases.base_at(cell(point))
	return owner == 0 or owner == base

static func _goal(site: RefCounted,pixel: Vector2i,target: Vector2i,claim: Rect2i,inside: bool,reach: int,outside: bool) -> bool:
	return (not inside or claim.has_point(pixel)) and (not outside or not claim.has_point(pixel)) and (pixel-target).length_squared() <= reach*reach and site.can_sense(pixel,0,target,0,reach)

static func _heuristic(pixel: Vector2i,target: Vector2i,reach: int) -> int:
	var d := target-pixel
	return maxi(0,absi(d.x)+absi(d.y)-reach)

static func next_step(site: RefCounted,bases: RefCounted,base: int,territory: Rect2i,origin: Vector2i,target: Vector2i,inside: bool,reach: int = ACCESS,outside: bool = false,margin: int = FORAGE_MARGIN,region: Rect2i = Rect2i()) -> Dictionary:
	var claim := bounds_pixels(territory)
	if margin not in [FORAGE_MARGIN,EXPEDITION_MARGIN,RETURN_MARGIN]:
		return {}
	var limit := claim.grow(margin)
	if region.has_area():
		limit=limit.intersection(region)
	if (inside and outside) or reach < 0 or reach > ACCESS or not _allowed(origin,limit,bases,base) or not _allowed(target,limit,bases,base):
		return {}
	if _goal(site,origin,target,claim,inside,reach,outside):
		return {"status":"access"}
	# When in a clear line, try a legal step reducing distance first.
	if site.can_sense(origin,0,target,0,256):
		var direct := target-origin
		var first := Vector2i(clampi(direct.x,-Movement.MAX_STEP,Movement.MAX_STEP),0)
		var second := Vector2i(0,clampi(direct.y,-Movement.MAX_STEP,Movement.MAX_STEP))
		var steps := [first,second] if absi(direct.x) >= absi(direct.y) else [second,first]
		for delta: Vector2i in steps:
			if delta != Vector2i.ZERO and _allowed(origin+delta,limit,bases,base) and site.can_step(origin,delta,0):
				return {"status":"walking","delta":delta}
	# A* over an 8px lattice anchored to the actor. A failed bounded search
	# waits/replans; it never crosses walls, teleports, or assumes access.
	var open: Array[Vector2i] = [origin]
	var cost: Dictionary = {origin:0}
	var parent: Dictionary = {origin:origin}
	var closed: Dictionary = {}
	for i in range(MAX_EXPANSIONS):
		if open.is_empty():
			break
		var best: int = 0
		var best_score: int = 2147483647
		var best_h: int = 2147483647
		for j in range(open.size()):
			var h: int = _heuristic(open[j],target,reach)
			var score: int = cost[open[j]]+h
			if score < best_score or (score == best_score and h < best_h):
				best_score = score
				best_h = h
				best = j
		var point: Vector2i = open[best]
		open.remove_at(best)
		closed[point] = true
		if _goal(site,point,target,claim,inside,reach,outside):
			while parent[point] != origin:
				point = parent[point]
			return {"status":"walking","delta":point-origin}
		for direction: Vector2i in DIRECTIONS:
			var delta := direction*Movement.MAX_STEP
			var neighbor := point+delta
			var next_cost: int = cost[point]+Movement.MAX_STEP
			if closed.has(neighbor) or not _allowed(neighbor,limit,bases,base) or next_cost >= cost.get(neighbor,2147483647) or not site.can_step(point,delta,0):
				continue
			if not cost.has(neighbor):
				open.append(neighbor)
			cost[neighbor] = next_cost
			parent[neighbor] = point
	return {}
