extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Move = preload("res://outbreak/civilian_movement.gd")
const Layout = preload("res://world/building_layout.gd")
const Terrain = preload("res://world/terrain.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

static func reference_walkable(pixel: Vector2i, floor: int) -> bool:
	if floor < 0 or floor > 1 or not Move.in_world(pixel - Vector2i(Move.RADIUS, Move.RADIUS)) or not Move.in_world(pixel + Vector2i(Move.RADIUS, Move.RADIUS)):
		return false
	var chunk := Terrain.chunk_at(Vector2(pixel))
	var descriptor := Layout.descriptor(chunk)
	if descriptor.is_empty():
		return floor == 0
	var local := Vector2(pixel - Vector2i(descriptor["origin"]))
	if floor == 1 and not Layout.upper_position_valid(local):
		return false
	var footprint := Rect2(local - Vector2(Move.RADIUS, Move.RADIUS), Vector2(2 * Move.RADIUS, 2 * Move.RADIUS))
	for wall in Layout.wall_rects():
		if wall.intersects(footprint, true):
			return false
	if floor == 1 and Rect2(72, 148, 48, 12).intersects(footprint, true):
		return false
	return true

static func reference_step(origin: Vector2i, delta: Vector2i, floor: int) -> bool:
	if not reference_walkable(origin, floor):
		return false
	# Check components before arithmetic to bound work and reject diagonal jumps.
	if absi(delta.x) > Move.MAX_STEP or absi(delta.y) > Move.MAX_STEP or (delta.x != 0 and delta.y != 0):
		return false
	var length: int = absi(delta.x) + absi(delta.y)
	var unit := Vector2i(signi(delta.x), signi(delta.y))
	for i in range(1, length + 1):
		if not reference_walkable(origin + unit * i, floor):
			return false
	return true

static func reference_steer(pixel: Vector2i, floor: int, target: Vector2i, flee: bool) -> Vector2i:
	# R4 algorithm with exact same collision function; isolate selection ordering.
	var best := Vector2i.ZERO
	var score: int = (pixel-target).length_squared()
	for direction in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		var delta: Vector2i = direction
		if not Move.can_step(pixel,delta,floor):
			continue
		var candidate: int = (pixel+delta-target).length_squared()
		if (flee and candidate > score) or (not flee and candidate < score):
			best = delta
			score = candidate
	return best

func _initialize() -> void:
	var r = Registry.new()
	check(r.configure([2, 3, 4, 5], 10000, 7), "configure")
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	check(r.spawn_at(origin + Vector2i(5, 5)) == 0, "wall spawn rejected")
	check(r.spawn_at(Vector2i(Terrain.MIN_PIXEL, 0)) == 0, "map edge footprint rejected")
	check(r.spawn_at(origin + Vector2i(96, 165), 1) == 0, "upper outside rejected")
	var wall: int = r.spawn_at(origin + Vector2i(30, 18))
	check(wall > 0, "valid interior")
	var before: Dictionary = r.entity(wall)
	check(not r.move_step(wall, Vector2i(0, -8)) and r.entity(wall) == before, "swept wall rejection atomic")
	check(not r.move_step(wall, Vector2i(9, 0)) and not r.move_step(wall, Vector2i(1, 1)) and r.entity(wall) == before, "oversized and diagonal rejected")
	var door: int = r.spawn_at(origin + Vector2i(96, 146))
	check(door > 0 and r.move_step(door, Vector2i(0, 8)) and r.move_step(door, Vector2i(0, 8)), "ground door traversable")
	check(r.entity(door)["pixel"] == origin + Vector2i(96, 162), "door destination")
	var upper: int = r.spawn_at(origin + Vector2i(96, 138), 1)
	var upper_before: Dictionary = r.entity(upper)
	check(upper > 0 and not r.move_step(upper, Vector2i(0, 8)) and r.entity(upper) == upper_before, "upper exit blocked")
	var cross: int = r.spawn_at(Vector2i(510, 32))
	check(cross > 0 and r.move_step(cross, Vector2i(4, 0)), "chunk border movement")
	check(r.entity(cross)["chunk"] == Vector2i(1, 0) and r.entity(cross)["id"] == cross, "chunk identity preserved")
	var civilian: int = r.spawn_at(Vector2i(32, 32))
	check(r.steer(civilian, Vector2i(42, 32)) and r.entity(civilian)["pixel"] == Vector2i(33, 32), "routine approaches waypoint")
	check(r.set_threat(civilian, true) and r.steer(civilian, Vector2i(42, 32)) and r.entity(civilian)["pixel"] == Vector2i(32, 32), "flee increases distance")
	check(r.set_threat(civilian, false) and r.steer(civilian, Vector2i(32, 32)) and r.entity(civilian)["pixel"] == Vector2i(32, 32), "at waypoint idle")
	check(not r.steer(civilian, Vector2i(99999, 0)), "invalid target")
	check(r.expose(civilian) and r.advance_ticks(14), "transform")
	check(not r.move_step(civilian, Vector2i.RIGHT) and not r.steer(civilian, Vector2i.ZERO), "transformed not civilian motion")
	check(r.mark_dead(cross) and not r.move_step(cross, Vector2i.RIGHT), "dead cannot move")
	check(not r.move_step(999, Vector2i.RIGHT), "unknown entity")
	check(not Move.can_step(Vector2i(Terrain.MAX_PIXEL - 6, 32), Vector2i(8, 0), 0), "world boundary")
	# Compare with the original exact geometry, including closed wall borders,
	# non-building lots, both floors, chunk transitions and world edges.
	var probes: Array[Vector2i] = []
	var xs := [-5,-4,-3,0,1,4,8,12,16,68,72,76,96,116,120,124,176,180,188,192,196,197]
	var ys := [-5,-4,-3,0,1,4,8,12,16,72,76,80,84,88,136,140,144,148,152,156,160,164,165]
	for cy in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
		for cx in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+1):
			var base := Vector2i(cx,cy)*Terrain.CHUNK_SIZE
			for local in [Vector2i(0,0),Vector2i(4,4),Vector2i(32,32),Vector2i(508,508),Vector2i(511,511)]:
				probes.append(base+local)
			# All corners and the outside/inside perimeter of every possible building.
			for x in xs:
				for y in [-5,-4,0,160,164,165]:
					probes.append(base+Layout.OFFSET+Vector2i(x,y))
			for y in ys:
				for x in [-5,-4,0,192,196,197]:
					probes.append(base+Layout.OFFSET+Vector2i(x,y))
	# Dense interior samples on the teaching lot, where all wall shapes exist.
	for x in xs:
		for y in ys:
			probes.append(origin+Vector2i(x,y))
	for point in probes:
		for floor in [0,1]:
			check(Move.walkable(point,floor) == reference_walkable(point,floor), "walkable oracle %s floor %d" % [point,floor])
	# Cardinal sweeps include zero, maximum step, oversize and invalid diagonal.
	var deltas := [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i(8,0),Vector2i(-8,0),Vector2i(0,8),Vector2i(0,-8),Vector2i(9,0),Vector2i(1,1)]
	for x in xs:
		for y in ys:
			var point: Vector2i = origin+Vector2i(x,y)
			for floor in [0,1]:
				for delta in deltas:
					check(Move.can_step(point,delta,floor) == reference_step(point,delta,floor), "swept movement oracle %s %s floor %d" % [point,delta,floor])
	for point in [Vector2i(-1025,32),Vector2i(511,32),Vector2i(Terrain.MIN_PIXEL+4,32),Vector2i(Terrain.MAX_PIXEL-5,32)]:
		for delta in deltas:
			check(Move.can_step(point,delta,0) == reference_step(point,delta,0), "chunk/edge sweep oracle")
	# Same-process timing of repeated open-ground collision checks, not a FPS claim.
	var road: Array[Vector2i] = []
	for x in range(32,256):
		road.append(Vector2i(x,32))
	var start: int = Time.get_ticks_usec()
	var old_hits: int = 0
	for repeat in range(100):
		for point in road:
			if reference_walkable(point,0):
				old_hits += 1
	var old_us: int = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	var new_hits: int = 0
	for repeat in range(100):
		for point in road:
			if Move.walkable(point,0):
				new_hits += 1
	var new_us: int = Time.get_ticks_usec()-start
	check(old_hits == new_hits and new_hits == 22400, "road benchmark results identical")
	print("OZ_MOVEMENT_FASTPATH_BENCH ",JSON.stringify({"queries":22400,"original_us":old_us,"optimized_us":new_us,"scope":"open-ground collision checks only"}))
	# Ordered selection oracle: ties, blocked better directions, invalid origins,
	# both floors, flee/chase, idle and map boundaries.
	var offsets: Array[Vector2i] = [Vector2i.ZERO,Vector2i(20,0),Vector2i(-20,0),Vector2i(0,20),Vector2i(0,-20),Vector2i(20,20),Vector2i(-20,20),Vector2i(20,-20),Vector2i(-20,-20),Vector2i(3,7),Vector2i(-7,3)]
	var steer_points: Array[Vector2i] = [Vector2i(32,32),Vector2i(511,32),Vector2i(-1025,32),Vector2i(Terrain.MIN_PIXEL+4,32),Vector2i(Terrain.MAX_PIXEL-5,32)]
	for x in xs:
		for y in ys:
			steer_points.append(origin+Vector2i(x,y))
	for point in steer_points:
		for floor in [0,1]:
			for offset in offsets:
				for flee in [false,true]:
					check(Move.best_cardinal_step(point,floor,point+offset,flee) == reference_steer(point,floor,point+offset,flee), "ordered steering oracle")
	var steer_old_us: int
	var steer_new_us: int
	var checksum_old := Vector2i.ZERO
	var checksum_new := Vector2i.ZERO
	start = Time.get_ticks_usec()
	for repeat in range(100):
		for point in road:
			checksum_old += reference_steer(point,0,point+Vector2i(30,15),repeat%2==0)
	steer_old_us = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for repeat in range(100):
		for point in road:
			checksum_new += Move.best_cardinal_step(point,0,point+Vector2i(30,15),repeat%2==0)
	steer_new_us = Time.get_ticks_usec()-start
	check(checksum_old == checksum_new, "steering benchmark checksum")
	print("OZ_STEERING_PRUNE_BENCH ",JSON.stringify({"queries":22400,"original_us":steer_old_us,"optimized_us":steer_new_us,"scope":"cardinal selection on open ground; not FPS"}))
	print("OZ_CIVILIAN_MOVEMENT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_CIVILIAN_MOVEMENT_PASS")
	quit(0 if failures == 0 else 1)
