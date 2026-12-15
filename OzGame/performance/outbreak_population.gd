extends RefCounted
## Fixed synthetic population. No disk, random global state or player damage.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Clock = preload("res://core/world_clock.gd")
const Sim = preload("res://outbreak/simulation.gd")
const Terrain = preload("res://world/terrain.gd")

static func populate(r: RefCounted, total: int, player: bool = false) -> bool:
	if total != 8 and total != 32 and total != 256:
		return false
	if r.count() != (1 if player else 0):
		return false
	# The first 32 records stay near the origin; the remainder are distributed
	# across the outer ring, outside the origin's active chunk radius.
	for i in range(r.count(), total):
		@warning_ignore("integer_division")
		var pixel := Vector2i(64 + (i % 16) * 8, 32 + (i / 16) * 24)
		if i >= 32:
			var off := i - 32
			@warning_ignore("integer_division")
			var group: int = off / 16
			var chunk := Vector2i(-4 if group % 2 == 0 else 3, -4 + group % 8)
			pixel = chunk * Terrain.CHUNK_SIZE + Vector2i(32 + (off % 16) * 6, 32)
		var id: int = r.spawn_at(pixel)
		if id == 0:
			return false
		if i % 2 == 0 and not r.expose(id):
			return false
	return true

static func create(total: int):
	var r = Registry.new()
	var g = Regions.new()
	var ai = Controller.new()
	var c = Clock.new()
	var sim = Sim.new()
	if not r.configure([1,1,1,1],10000,2701) or not r.configure_combat(12,1,1,60):
		return null
	if not g.configure(r,50,40,30,80) or not ai.configure(r,120,120,12,120):
		return null
	if not populate(r,total) or not sim.configure(c,r,g,ai):
		return null
	return sim
