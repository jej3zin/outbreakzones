extends Node2D
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Building = preload("res://world/explorable_building.gd")
var _active: Dictionary = {}
var _center := Vector2i(999999, 999999)
var _inside_id: String = ""
var _hidden: Node2D = null

func sync_to(pixel: Vector2) -> void:
	var center := Terrain.chunk_at(pixel)
	if center != _center:
		var wanted := Terrain.wanted_chunks(center)
		for chunk in _active.keys():
			if not wanted.has(chunk):
				var building: Node2D = _active[chunk]
				if building == _hidden:
					_hidden = null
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
	# Each descriptor is entirely within its own chunk. Only that chunk can contain the player.
	var candidate: Node2D = _active.get(center)
	var inside: Node2D = null
	if candidate != null and candidate.contains_player(pixel):
		inside = candidate
	if _hidden != inside:
		if is_instance_valid(_hidden):
			_hidden.set_roof_visible(true)
		_hidden = inside
		if _hidden != null:
			_hidden.set_roof_visible(false)
	_inside_id = "" if _hidden == null else _hidden.building_id

func active_count() -> int:
	return _active.size()

func building_at(chunk: Vector2i) -> Node2D:
	return _active.get(chunk) as Node2D

func interior_id() -> String:
	return _inside_id
