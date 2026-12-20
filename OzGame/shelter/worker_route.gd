extends RefCounted
## One transient search per order. No simulation ticks or inventory changes here.
const Terrain = preload("res://world/terrain.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Placement = preload("res://shelter/placement.gd")
const DIRECTIONS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const EXPANSIONS := 12
var _revision := -1
var _bounds := Rect2i()
var _expected := Vector2i.ZERO
var _queue: Array[Vector2i] = []
var _cursor := 0
var _parent := {}
var _path: Array[Vector2i] = []
var _blocked := false

func _reset(origin: Vector2i, bounds: Rect2i, revision: int) -> void:
	_expected = origin
	_bounds = bounds
	_revision = revision
	_queue.clear()
	_queue.append(origin)
	_cursor = 0
	_parent.clear()
	_parent[origin] = origin
	_path.clear()
	_blocked = false

func _goal(site: RefCounted, pixel: Vector2i, cell: Vector3i) -> bool:
	if Placement.footprint(cell).grow(Placement.CLEARANCE).has_point(Vector2(pixel)):
		return false
	return site.can_sense(pixel,0,Placement.center(cell),0,Placement.REACH)

# Try a clear cardinal route first. Never commit a partial route. Blocked
# shortcuts retain the original bounded flood search and gate invalidation.
func _direct(site: RefCounted, cell: Vector3i) -> void:
	var point := _expected
	var center := Placement.center(cell)
	var steps: Array[Vector2i] = []
	for i in range(64):
		var d := center-point
		var delta := Vector2i(clampi(d.x,-Movement.MAX_STEP,Movement.MAX_STEP),0)
		if delta.x == 0:
			delta.y = clampi(d.y,-Movement.MAX_STEP,Movement.MAX_STEP)
		if delta == Vector2i.ZERO or not _bounds.has_point(point+delta) or not site.can_step(point,delta,0):
			return
		point += delta
		steps.append(point)
		if _goal(site,point,cell):
			steps.reverse()
			_path = steps
			_queue.clear()
			_parent.clear()
			return

func _search(site: RefCounted, cell: Vector3i) -> void:
	for _i in range(EXPANSIONS):
		if _cursor >= _queue.size():
			_blocked = true
			_parent.clear()
			_queue.clear()
			return
		var point := _queue[_cursor]
		_cursor += 1
		if _goal(site,point,cell):
			while point != _expected:
				_path.append(point)
				point = _parent[point]
			_queue.clear()
			_parent.clear()
			return
		for direction: Vector2i in DIRECTIONS:
			var delta := direction * Movement.MAX_STEP
			var neighbor := point + delta
			if _bounds.has_point(neighbor) and not _parent.has(neighbor) and site.can_step(point,delta,0):
				_parent[neighbor] = point
				_queue.append(neighbor)

func approach(actors: RefCounted, site: RefCounted, territory: Rect2i, worker: int, cell: Vector3i) -> String:
	var actor: Dictionary = actors.actor_view(worker)
	var origin: Vector2i = actor["pixel"]
	var bounds := Rect2i(territory.position * Terrain.TILE_SIZE,territory.size * Terrain.TILE_SIZE)
	if actor["floor"] != 0 or not bounds.has_point(origin):
		_revision = -1
		return "outside"
	if _goal(site,origin,cell):
		# The final placement guard can still reject a different actor in the plot.
		return "access"
	var revision: int = site.geometry_revision()
	if origin != _expected or revision != _revision or bounds != _bounds:
		_reset(origin,bounds,revision)
		_direct(site,cell)
	if _path.is_empty() and not _blocked:
		_search(site,cell)
	if _blocked:
		return "blocked"
	if _path.is_empty():
		return "planning"
	var destination: Vector2i = _path.back()
	var delta := destination - origin
	if not site.can_step(origin,delta,0) or not actors.move_step(worker,delta):
		_revision = -1
		return "blocked"
	_path.pop_back()
	_expected = destination
	return "walking"
