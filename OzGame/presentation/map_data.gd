extends RefCounted
## Session-only cartography. No NPC, infection, loot or global simulation data.
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const SAMPLE := 16
const CHUNK_IMAGE := 32
const MAP_SIZE := 256
const UNKNOWN := Color("#191e20")
const COLORS := [
	Color("#53634b"), Color("#5b6b53"), Color("#3e4446"), Color("#8b8978"),
	Color("#816849"), Color("#67696a"), Color("#3e4446"), Color("#3e4446")]
var _visited: Dictionary = {}
var waypoint: Variant = null
var revision := 0

static func valid_pixel(pixel: Vector2) -> bool:
	return pixel.is_finite() and pixel.x >= Terrain.MIN_PIXEL and pixel.y >= Terrain.MIN_PIXEL and pixel.x < Terrain.MAX_PIXEL and pixel.y < Terrain.MAX_PIXEL

func track(pixel: Vector2) -> void:
	if not valid_pixel(pixel):
		return
	var chunk := Terrain.chunk_at(pixel)
	if not _visited.has(chunk):
		_visited[chunk] = true
		revision += 1

func reset(pixel: Vector2) -> void:
	_visited.clear()
	waypoint = null
	revision += 1
	track(pixel)

func known(pixel: Vector2) -> bool:
	return valid_pixel(pixel) and _visited.has(Terrain.chunk_at(pixel))

func visited_count() -> int:
	return _visited.size()

func set_waypoint(pixel: Vector2) -> bool:
	if not known(pixel):
		return false
	waypoint = pixel
	return true

func clear_waypoint() -> void:
	waypoint = null

static func clamp_origin(origin: Vector2, span: float) -> Vector2:
	var limit := float(Terrain.MAX_PIXEL)-span
	return origin.clamp(Vector2(Terrain.MIN_PIXEL,Terrain.MIN_PIXEL),Vector2(limit,limit))

static func world_to_surface(pixel: Vector2, origin: Vector2, span: float, size: Vector2) -> Vector2:
	return (pixel-origin)/span*size

static func surface_to_world(pixel: Vector2, origin: Vector2, span: float, size: Vector2) -> Vector2:
	return origin+pixel/size*span

func chart() -> Image:
	var image := Image.create(MAP_SIZE,MAP_SIZE,false,Image.FORMAT_RGBA8)
	image.fill(UNKNOWN)
	for chunk in _visited:
		var base: Vector2i = (chunk-Vector2i(Terrain.MIN_CHUNK,Terrain.MIN_CHUNK))*CHUNK_IMAGE
		var cells: Vector2i = chunk*Terrain.CHUNK_TILES
		for y in Terrain.CHUNK_TILES:
			for x in Terrain.CHUNK_TILES:
				var kind := Terrain.tile_at(cells+Vector2i(x,y))
				image.fill_rect(Rect2i(base+Vector2i(x,y)*2,Vector2i(2,2)),COLORS[kind])
		var descriptor := Layout.descriptor(chunk)
		if not descriptor.is_empty():
			# Actual static footprint: 112px offset, 192×160 size / 16 world px per image sample.
			var local: Vector2i = descriptor.origin-chunk*Terrain.CHUNK_SIZE
			var start := base+Vector2i(Vector2(local)/SAMPLE)
			var footprint := Vector2i(Vector2(Layout.SIZE)/SAMPLE)
			image.fill_rect(Rect2i(start,footprint),Color("#9c856a") if descriptor.kind == "house" else Color("#b09b77"))
	return image
