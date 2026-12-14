extends Node2D
const Terrain = preload("res://world/terrain.gd")
var _active: Dictionary = {}
var _tileset: TileSet
var _center := Vector2i(999999, 999999)

func _ready() -> void:
	_tileset = Terrain.make_tileset()
	z_index = -10

func sync_to(pixel: Vector2) -> void:
	var center := Terrain.chunk_at(pixel)
	if center == _center:
		return
	var wanted := Terrain.wanted_chunks(center)
	# Remove first so the hard active-chunk bound applies even during transition.
	for chunk in _active.keys():
		if not wanted.has(chunk):
			var layer: TileMapLayer = _active[chunk]
			remove_child(layer)
			layer.queue_free()
			_active.erase(chunk)
	for chunk in wanted:
		if not _active.has(chunk):
			_load(chunk)
	_center = center

func _load(chunk: Vector2i) -> void:
	var layer := TileMapLayer.new()
	layer.name = "Chunk_%d_%d" % [chunk.x, chunk.y]
	layer.tile_set = _tileset
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.position = Vector2(chunk * Terrain.CHUNK_SIZE)
	layer.collision_enabled = false
	layer.navigation_enabled = false
	var origin := chunk * Terrain.CHUNK_TILES
	for y in range(Terrain.CHUNK_TILES):
		for x in range(Terrain.CHUNK_TILES):
			var local := Vector2i(x, y)
			layer.set_cell(local, 0, Vector2i(Terrain.tile_at(origin + local), 0))
	add_child(layer)
	_active[chunk] = layer

func active_count() -> int:
	return _active.size()

func has_chunk(chunk: Vector2i) -> bool:
	return _active.has(chunk)

func active_layer(chunk: Vector2i) -> TileMapLayer:
	return _active.get(chunk) as TileMapLayer
