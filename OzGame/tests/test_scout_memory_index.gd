extends SceneTree
const Memory = preload("res://shelter/scout_memory.gd")
const Terrain = preload("res://world/terrain.gd")

func reference(rows: Array, pixel: Vector2i) -> int:
	var newest := -1
	for row in rows:
		if row["kind"] == Memory.VISIT and pixel.distance_squared_to(row["pixel"]) <= 32*32:
			newest = maxi(newest, row["tick"])
	return newest

func _initialize() -> void:
	var memory := Memory.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 44981
	var points: Array[Vector2i] = []
	for p in [Vector2i(Terrain.MIN_PIXEL, Terrain.MIN_PIXEL), Vector2i(Terrain.MAX_PIXEL-1,Terrain.MAX_PIXEL-1), Vector2i(-32,-32), Vector2i(0,0)]:
		for dx in [-33,-32,-31,-1,0,1,31,32,33]:
			for dy in [-33,-32,-31,-1,0,1,31,32,33]:
				points.append(p+Vector2i(dx,dy))
	for i in range(256):
		points.append(Vector2i(rng.randi_range(Terrain.MIN_PIXEL-32,Terrain.MAX_PIXEL+32),rng.randi_range(Terrain.MIN_PIXEL-32,Terrain.MAX_PIXEL+32)))
	var checks := 0
	var failures := 0
	for count in [0,1,8,9,10,16,63,64,80]:
		memory.clear()
		for i in range(count):
			var p := Vector2i(-32+(i%8)*32, -32+(i/8)*32)
			if i%5 == 0:
				p = Vector2i(Terrain.MIN_PIXEL+(i%8)*32,Terrain.MAX_PIXEL-1-(i/8)*32)
			memory.visit(2,p,i)
		var rows := memory.checkpoint()
		for p in points:
			checks += 1
			if memory.last_visit(2,p) != reference(rows,p):
				failures += 1
				if failures < 8:
					push_error("Visit index differs at %s with %d visits" % [p,count])
	# Full memory, deterministic equivalent queries. Timing is diagnostic only;
	# never fail a functional test because of noisy CI wall-clock scheduling.
	var rows := memory.checkpoint()
	var original := 0
	var indexed := 0
	var start := Time.get_ticks_usec()
	for i in range(20000):
		original += reference(rows,points[i%points.size()])
	var scan_us := Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for i in range(20000):
		indexed += memory.last_visit(2,points[i%points.size()])
	var index_us := Time.get_ticks_usec()-start
	checks += 1
	if indexed != original:
		failures += 1
	print("MEMORY INDEX PERF: scan_us=%d query_us=%d checksum=%d" % [scan_us,index_us,indexed])
	print("MEMORY INDEX: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
