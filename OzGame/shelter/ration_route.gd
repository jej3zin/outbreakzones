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
const MIGRATION_EXPANSIONS: int = 128

static func cell(pixel: Vector2i) -> Vector3i:
	return Vector3i(floori(float(pixel.x)/Terrain.TILE_SIZE),floori(float(pixel.y)/Terrain.TILE_SIZE),0)

static func bounds_pixels(bounds: Rect2i) -> Rect2i:
	return Rect2i(bounds.position*Terrain.TILE_SIZE,bounds.size*Terrain.TILE_SIZE)

static func _allowed(point: Vector2i,limit: Rect2i,bases: RefCounted,base: int,other_base: int = 0) -> bool:
	if not limit.has_point(point):
		return false
	var owner: int = bases.base_at(cell(point))
	return owner == 0 or owner == base or owner == other_base

static func _goal(site: RefCounted,pixel: Vector2i,target: Vector2i,claim: Rect2i,inside: bool,reach: int,outside: bool) -> bool:
	return (not inside or claim.has_point(pixel)) and (not outside or not claim.has_point(pixel)) and (pixel-target).length_squared() <= reach*reach and site.can_sense(pixel,0,target,0,reach)

static func _heuristic(pixel: Vector2i,target: Vector2i,reach: int) -> int:
	var d := target-pixel
	return maxi(0,absi(d.x)+absi(d.y)-reach)

# Route cache is optional and owned by the migration adapter. The
# legacy ration/work callers still receive only one step.
static func _migration_path(parent: Dictionary,origin: Vector2i,point: Vector2i,stride: int) -> Dictionary:
	var path: Array[Vector2i]=[]
	var chain: Array[Vector2i]=[point]
	while point!=origin:
		point=parent[point]
		chain.push_front(point)
	for i in range(1,chain.size()):
		var start:=chain[i-1]
		var step: Vector2i=(chain[i]-start)/int(stride/Movement.MAX_STEP)
		for j in range(1,int(stride/Movement.MAX_STEP)+1):
			path.append(start+step*j)
	return {"status":"walking","delta":path[0]-origin,"path":path} if not path.is_empty() else {}

static func next_step(site: RefCounted,bases: RefCounted,base: int,territory: Rect2i,origin: Vector2i,target: Vector2i,inside: bool,reach: int = ACCESS,outside: bool = false,margin: int = FORAGE_MARGIN,region: Rect2i = Rect2i(),other_base: int = 0,travel_limit: Rect2i = Rect2i(),long_range: bool = false) -> Dictionary:
	var claim := bounds_pixels(territory)
	if margin not in [FORAGE_MARGIN,EXPEDITION_MARGIN,RETURN_MARGIN]:
		return {}
	var limit := travel_limit if travel_limit.has_area() else claim.grow(margin)
	if region.has_area():
		limit=limit.intersection(region)
	if (inside and outside) or reach < 0 or reach > ACCESS or not _allowed(origin,limit,bases,base,other_base) or not _allowed(target,limit,bases,base,other_base):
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
			if delta != Vector2i.ZERO and _allowed(origin+delta,limit,bases,base,other_base) and site.can_step(origin,delta,0):
				return {"status":"walking","delta":delta}
	# A* on an actor-anchored lattice: 8px normally, 32px for migration.
	# Every coarse edge is independently checked in four legal 8px steps.
	var open: Array[Vector2i] = [origin]
	var cost: Dictionary = {origin:0}
	var parent: Dictionary = {origin:origin}
	var closed: Dictionary = {}
	var nearest := origin
	var near_h := _heuristic(origin,target,reach)
	var coarse:=other_base!=0 or long_range
	var stride:=Movement.MAX_STEP*4 if coarse else Movement.MAX_STEP
	for i in range(MIGRATION_EXPANSIONS if coarse else MAX_EXPANSIONS):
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
		if coarse and best_h<near_h:
			near_h=best_h
			nearest=point
		if _goal(site,point,target,claim,inside,reach,outside):
			if coarse:
				return _migration_path(parent,origin,point,stride)
			while parent[point] != origin:
				point = parent[point]
			return {"status":"walking","delta":(point-origin)/int(stride/Movement.MAX_STEP)}
		for direction: Vector2i in DIRECTIONS:
			var delta := direction*stride
			var neighbor := point+delta
			var next_cost: int = cost[point]+stride
			if closed.has(neighbor) or not _allowed(neighbor,limit,bases,base,other_base) or next_cost >= cost.get(neighbor,2147483647):
				continue
			if not coarse:
				if not site.can_step(point,delta,0):
					continue
			else:
				var legal:=true
				for sub in range(int(stride/Movement.MAX_STEP)):
					var start:=point+direction*Movement.MAX_STEP*sub
					var small:=direction*Movement.MAX_STEP
					if not _allowed(start+small,limit,bases,base,other_base) or not site.can_step(start,small,0):
						legal=false
						break
				if not legal:
					continue
			if not cost.has(neighbor):
				open.append(neighbor)
			cost[neighbor] = next_cost
			parent[neighbor] = point
	# A distant route may exceed the bounded search. Advance only along
	# an explored legal path which reduces remaining distance; otherwise wait.
	if coarse and nearest!=origin:
		return _migration_path(parent,origin,nearest,stride)
	return {}
