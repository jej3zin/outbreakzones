extends Node2D
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Building = preload("res://world/explorable_building.gd")
var _active: Dictionary = {}
var _center := Vector2i(999999, 999999)
var _inside_id: String = ""

func sync_to(pixel: Vector2) -> void:
	var center := Terrain.chunk_at(pixel)
	if center != _center:
		var wanted := Terrain.wanted_chunks(center)
		for chunk in _active.keys():
			if not wanted.has(chunk):
				var building: Node2D = _active[chunk]
				remove_child(building)
				building.queue_free()
				_active.erase(chunk)
		for chunk in wanted:
			if _active.has(chunk):
				continue
			var descriptor := Layout.descriptor(chunk)
			if descriptor.is_empty():
				continue
			var building := Building.new()
			building.name = "Building_%d_%d" % [chunk.x, chunk.y]
			building.configure(descriptor)
			add_child(building)
			_active[chunk] = building
		_center = center
	_inside_id = ""
	# At most 25 inexpensive geometric checks; no physics queries or per-building process.
	for building in _active.values():
		building.update_roof(pixel)
		if building.contains_player(pixel):
			_inside_id = building.building_id

func active_count() -> int:
	return _active.size()

func building_at(chunk: Vector2i) -> Node2D:
	return _active.get(chunk) as Node2D

func interior_id() -> String:
	return _inside_id
