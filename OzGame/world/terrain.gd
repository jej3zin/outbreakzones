extends RefCounted
## Provisional world contract; pixel sprite size is independent of tile size.
const TILE_SIZE: int = 32
const CHUNK_TILES: int = 16
const CHUNK_SIZE: int = TILE_SIZE * CHUNK_TILES
const MIN_CHUNK: int = -4
const MAX_CHUNK: int = 3
const MIN_PIXEL: int = MIN_CHUNK * CHUNK_SIZE
const MAX_PIXEL: int = (MAX_CHUNK + 1) * CHUNK_SIZE
const ACTIVE_RADIUS: int = 2
const MAX_ACTIVE: int = 25
const SEED: int = 2701
enum Terrain { GRASS, GRASS_ALT, ROAD, SIDEWALK, DIRT, PARKING, LANE_H, LANE_V }

static func chunk_at(pixel: Vector2) -> Vector2i:
	return Vector2i(floori(pixel.x / CHUNK_SIZE), floori(pixel.y / CHUNK_SIZE))

static func valid_chunk(chunk: Vector2i) -> bool:
	return chunk.x >= MIN_CHUNK and chunk.x <= MAX_CHUNK and chunk.y >= MIN_CHUNK and chunk.y <= MAX_CHUNK

static func wanted_chunks(center: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(center.y - ACTIVE_RADIUS, center.y + ACTIVE_RADIUS + 1):
		for x in range(center.x - ACTIVE_RADIUS, center.x + ACTIVE_RADIUS + 1):
			var chunk := Vector2i(x, y)
			if valid_chunk(chunk):
				result.append(chunk)
	return result

static func tile_at(cell: Vector2i, seed: int = SEED) -> int:
	# Global coordinates, never local chunk coordinates: no seams or RNG-order dependence.
	var x := posmod(cell.x, CHUNK_TILES)
	var y := posmod(cell.y, CHUNK_TILES)
	var road_x := x == 0 or x == 1 or x == 15
	var road_y := y == 0 or y == 1 or y == 15
	if road_x or road_y:
		if x == 0 and not road_y and posmod(cell.y, 2) == 0:
			return Terrain.LANE_V
		if y == 0 and not road_x and posmod(cell.x, 2) == 0:
			return Terrain.LANE_H
		return Terrain.ROAD
	if x == 2 or x == 14 or y == 2 or y == 14:
		return Terrain.SIDEWALK
	var district := Vector2i(floori(float(cell.x) / CHUNK_TILES), floori(float(cell.y) / CHUNK_TILES))
	var kind := posmod(district.x * 11 + district.y * 17 + seed, 5)
	if kind == 0 and x >= 3 and x <= 10 and y >= 3 and y <= 8:
		return Terrain.PARKING
	if kind == 1 and x >= 6 and x <= 11 and y >= 6 and y <= 11:
		return Terrain.DIRT
	var variation := posmod(cell.x * 37 + cell.y * 73 + seed, 7)
	return Terrain.GRASS_ALT if variation == 0 else Terrain.GRASS

static func make_tileset() -> TileSet:
	var size := TILE_SIZE
	var image := Image.create(size * 8, size, false, Image.FORMAT_RGBA8)
	var palette: Array[Color] = [
		Color("#536947"), Color("#5a704d"), Color("#41464a"), Color("#a09c8f"),
		Color("#816f51"), Color("#565a5b"), Color("#41464a"), Color("#41464a")
	]
	for i in range(palette.size()):
		image.fill_rect(Rect2i(i * size, 0, size, size), palette[i])
		if i == Terrain.GRASS or i == Terrain.GRASS_ALT:
			for k in range(6):
				image.set_pixel(i * size + posmod(k * 7 + 3, size), posmod(k * 11 + 5, size), palette[i].darkened(0.15))
		elif i == Terrain.SIDEWALK:
			image.fill_rect(Rect2i(i * size, 0, size, 1), palette[i].darkened(0.15))
			image.fill_rect(Rect2i(i * size, 0, 1, size), palette[i].darkened(0.15))
		elif i == Terrain.LANE_H:
			image.fill_rect(Rect2i(i * size + 4, 15, size - 8, 2), Color("#cbb66b"))
		elif i == Terrain.LANE_V:
			image.fill_rect(Rect2i(i * size + 15, 4, 2, size - 8), Color("#cbb66b"))
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(size, size)
	for i in range(palette.size()):
		source.create_tile(Vector2i(i, 0))
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(size, size)
	tiles.add_source(source, 0)
	return tiles
