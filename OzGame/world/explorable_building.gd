extends Node2D
const Layout = preload("res://world/building_layout.gd")
var building_id: String = ""
var building_kind: String = ""
var _roof: Node2D
var _walls: Node2D
var _upper_visual: Node2D
var _floor_level: int = 0

func configure(descriptor: Dictionary) -> void:
	building_id = descriptor["id"]
	building_kind = descriptor["kind"]
	position = Vector2(descriptor["origin"])

func _ready() -> void:
	var floor_layer := Node2D.new()
	floor_layer.name = "Floor"
	floor_layer.z_index = -2
	add_child(floor_layer)
	_rectangle(floor_layer, Rect2(Vector2.ZERO, Vector2(Layout.SIZE)), Color("#ac9778") if building_kind == "house" else Color("#a6aaa6"))
	_rectangle(floor_layer, Rect2(12, 12, 168, 64), Color("#beaa8a") if building_kind == "house" else Color("#b5b9b5"))
	_rectangle(floor_layer, Rect2(72, 148, 48, 12), Color("#8d7862"))
	_walls = Node2D.new()
	_walls.name = "Walls"
	_walls.z_index = 1
	add_child(_walls)
	var index: int = 0
	for bounds in Layout.wall_rects():
		var body := StaticBody2D.new()
		body.name = "Wall_%d" % index
		body.position = bounds.get_center()
		body.collision_layer = 1
		body.collision_mask = 2
		var shape := RectangleShape2D.new()
		shape.size = bounds.size
		var collider := CollisionShape2D.new()
		collider.name = "CollisionShape2D"
		collider.shape = shape
		body.add_child(collider)
		_rectangle(body, Rect2(-bounds.size / 2.0, bounds.size), Color("#60584e"))
		_walls.add_child(body)
		index += 1
	# Ground and upper share the footprint. Only an upper actor collides with this closure.
	var upper_door := StaticBody2D.new()
	upper_door.name = "UpperDoorWall"
	upper_door.position = Vector2(96, 154)
	upper_door.collision_layer = 4
	upper_door.collision_mask = 0
	var upper_shape := RectangleShape2D.new()
	upper_shape.size = Vector2(48, 12)
	var upper_collider := CollisionShape2D.new()
	upper_collider.shape = upper_shape
	upper_door.add_child(upper_collider)
	add_child(upper_door)
	_upper_visual = Node2D.new()
	_upper_visual.name = "UpperFloorVisual"
	_upper_visual.z_index = -1
	add_child(_upper_visual)
	_rectangle(_upper_visual, Rect2(12, 12, 168, 136), Color("#8194a6"))
	_rectangle(_upper_visual, Rect2(12, 12, 168, 64), Color("#a2b1bd"))
	_rectangle(_upper_visual, Rect2(72, 148, 48, 12), Color("#60584e"))
	_upper_visual.hide()
	var stairs := Node2D.new()
	stairs.name = "Stairs"
	stairs.z_index = -1
	add_child(stairs)
	_rectangle(stairs, Layout.stair_rect(), Color("#d4c19a"))
	for step in range(4):
		_rectangle(stairs, Rect2(134, 103 + step * 7, 28, 2), Color("#514a43"))
	# Roof is purely visual; hiding it never modifies physics.
	_roof = Node2D.new()
	_roof.name = "Roof"
	_roof.z_index = 5
	add_child(_roof)
	var roof_color := Color("#82504a") if building_kind == "house" else Color("#64717a")
	_rectangle(_roof, Rect2(Vector2.ZERO, Vector2(Layout.SIZE)), roof_color)
	_rectangle(_roof, Rect2(0, 0, 192, 80), roof_color.lightened(0.12))
	_rectangle(_roof, Rect2(0, 77, 192, 4), roof_color.darkened(0.25))
	_rectangle(_roof, Rect2(0, 156, 192, 4), roof_color.darkened(0.30))
	# Small original placeholder entry awning identifies the open doorway.
	_rectangle(_roof, Rect2(72, 146, 48, 14), Color("#d6bf91"))

func _rectangle(parent: Node2D, bounds: Rect2, color: Color) -> void:
	var polygon := Polygon2D.new()
	var p := bounds.position
	var e := bounds.end
	polygon.polygon = PackedVector2Array([p, Vector2(e.x,p.y), e, Vector2(p.x,e.y)])
	polygon.color = color
	parent.add_child(polygon)

func contains_player(pixel: Vector2) -> bool:
	return Layout.inside(to_local(pixel))

func update_roof(pixel: Vector2) -> void:
	set_roof_visible(not contains_player(pixel))

func set_roof_visible(value: bool) -> void:
	if _roof.visible != value:
		_roof.visible = value

func roof_visible() -> bool:
	return _roof.visible

func wall_count() -> int:
	return _walls.get_child_count()

func set_floor_level(level: int) -> void:
	_floor_level = level
	_upper_visual.visible = level == 1

func floor_level() -> int:
	return _floor_level

func at_stairs(pixel: Vector2) -> bool:
	return Layout.stair_rect().has_point(to_local(pixel))
