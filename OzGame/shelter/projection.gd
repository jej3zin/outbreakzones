extends Node2D
## H02b: detached ground-floor projection. Call outside physics query flush.
## The parent transform must be identity in world coordinates.
const Placement = preload("res://shelter/placement.gd")
const Construction = preload("res://shelter/construction.gd")
const Terrain = preload("res://world/terrain.gd")
var _bodies: Dictionary = {}
var _kinds: Dictionary = {}

func _rect(body: StaticBody2D, rect: Rect2, color: Color) -> void:
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	polygon.color = color
	body.add_child(polygon)

func _make(cell: Vector3i, kind: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = Vector2(Placement.center(cell))
	body.collision_layer = 0 if kind == "gate_open" else 1
	body.collision_mask = 0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2.ONE * Terrain.TILE_SIZE
	collider.shape = shape
	collider.disabled = kind == "gate_open"
	body.add_child(collider)
	# Original provisional pixel-style geometry, no external texture dependency.
	if kind != "gate_open":
		_rect(body,Rect2(-16,-16,32,32),Color("#302c28"))
	match kind:
		"barricade":
			_rect(body,Rect2(-14,-12,28,10),Color("#9a7952"))
			_rect(body,Rect2(-14,3,28,10),Color("#846644"))
			_rect(body,Rect2(-9,-14,5,28),Color("#56412d"))
			_rect(body,Rect2(5,-14,5,28),Color("#56412d"))
		"wall":
			_rect(body,Rect2(-14,-14,28,28),Color("#78776d"))
			for y in [-7,1,9]:
				_rect(body,Rect2(-14,y,28,2),Color("#42433e"))
			_rect(body,Rect2(-1,-14,2,7),Color("#42433e"))
			_rect(body,Rect2(6,-5,2,6),Color("#42433e"))
		"gate_open":
			_rect(body,Rect2(-16,-16,4,32),Color("#795b3c"))
			_rect(body,Rect2(12,-16,4,32),Color("#795b3c"))
		"gate":
			_rect(body,Rect2(-14,-14,28,28),Color("#795b3c"))
			_rect(body,Rect2(-2,-14,4,28),Color("#302c28"))
			_rect(body,Rect2(-14,-9,28,4),Color("#aaa496"))
			_rect(body,Rect2(-14,5,28,4),Color("#aaa496"))
	return body

func sync_view(state: Dictionary, floor: int) -> bool:
	if floor not in [0,1] or state.size() > Construction.MAX_STRUCTURES:
		return false
	for cell in state:
		if typeof(cell) != TYPE_VECTOR3I or not Placement.allowed_cell(cell):
			return false
		if typeof(state[cell]) != TYPE_STRING or (state[cell] != "gate_open" and Construction.recipe(state[cell]).is_empty()):
			return false
	var wanted: Dictionary = state if floor == 0 else {}
	for cell in _bodies.keys():
		if not wanted.has(cell) or _kinds[cell] != wanted[cell]:
			var body: StaticBody2D = _bodies[cell]
			remove_child(body)
			body.queue_free()
			_bodies.erase(cell)
			_kinds.erase(cell)
	for cell in wanted:
		if _bodies.has(cell):
			continue
		var body := _make(cell,wanted[cell])
		add_child(body)
		_bodies[cell] = body
		_kinds[cell] = wanted[cell]
	return true

func visible_count() -> int:
	return _bodies.size()
