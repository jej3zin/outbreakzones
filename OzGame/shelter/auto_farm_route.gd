extends RefCounted
## Stateless bounded work routing. Recomputed from actual world state on
## every sample, so no hidden route cache or F5/F9 divergence.
const Placement = preload("res://shelter/placement.gd")
const Route = preload("res://shelter/ration_route.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const MAX_EXPANSIONS: int = 160
const DIRECTIONS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]

static func _goal(site: RefCounted,point: Vector2i,cell: Vector3i,repair: bool = false) -> bool:
	if repair:
		return site._can_interact({"pixel":point,"floor":0},cell)
	return not Placement.footprint(cell).grow(Placement.CLEARANCE).has_point(Vector2(point)) and site.can_sense(point,0,Placement.center(cell),0,Placement.REACH)

static func _h(point: Vector2i,target: Vector2i) -> int:
	var d := target-point
	return maxi(0,absi(d.x)+absi(d.y)-Placement.REACH)

static func next_step(site: RefCounted,territory: Rect2i,origin: Vector2i,cell: Vector3i,repair: bool = false) -> Dictionary:
	var limit := Route.bounds_pixels(territory)
	if not limit.has_point(origin) or cell.z != 0 or not territory.has_point(Vector2i(cell.x,cell.y)):
		return {}
	if _goal(site,origin,cell,repair):
		return {"status":"access"}
	var target := Placement.center(cell)
	# Clear line shortcut: never leave the actual claim on any step.
	if site.can_sense(origin,0,target,0,256) and not Placement.footprint(cell).grow(Placement.CLEARANCE).has_point(Vector2(origin)):
		var diff := target-origin
		var x := Vector2i(clampi(diff.x,-Movement.MAX_STEP,Movement.MAX_STEP),0)
		var y := Vector2i(0,clampi(diff.y,-Movement.MAX_STEP,Movement.MAX_STEP))
		for step: Vector2i in ([x,y] if absi(diff.x)>=absi(diff.y) else [y,x]):
			if step != Vector2i.ZERO and limit.has_point(origin+step) and site.can_step(origin,step,0):
				return {"status":"walking","delta":step}
	var open: Array[Vector2i] = [origin]
	var cost: Dictionary = {origin:0}
	var parent: Dictionary = {origin:origin}
	var closed: Dictionary = {}
	for i in range(MAX_EXPANSIONS):
		if open.is_empty():
			break
		var best := 0
		var score := 2147483647
		var best_h := 2147483647
		for j in range(open.size()):
			var h := _h(open[j],target)
			var f: int = cost[open[j]]+h
			if f < score or (f == score and h < best_h):
				best = j
				score = f
				best_h = h
		var point: Vector2i = open[best]
		open.remove_at(best)
		closed[point] = true
		if _goal(site,point,cell,repair):
			while parent[point] != origin:
				point = parent[point]
			return {"status":"walking","delta":point-origin}
		for d: Vector2i in DIRECTIONS:
			var delta := d*Movement.MAX_STEP
			var neighbor := point+delta
			var next_cost: int = cost[point]+Movement.MAX_STEP
			if closed.has(neighbor) or not limit.has_point(neighbor) or next_cost >= cost.get(neighbor,2147483647) or not site.can_step(point,delta,0):
				continue
			if not cost.has(neighbor):
				open.append(neighbor)
			cost[neighbor] = next_cost
			parent[neighbor] = point
	return {}
