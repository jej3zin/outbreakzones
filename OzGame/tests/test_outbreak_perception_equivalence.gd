extends SceneTree
const Sense = preload("res://outbreak/infected_perception.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
var checks: int = 0
var failures: int = 0
var seen: int = 0
var blocked: int = 0

# Frozen pre-optimization reference. Same integer rounding, edge clearance,
# and wall tests; no fast path.
func reference(a: Vector2i, af: int, b: Vector2i, bf: int, radius: int) -> bool:
	if radius < 0 or radius > Sense.MAX_RANGE or af != bf:
		return false
	if not Sense.valid_position(a,af) or not Sense.valid_position(b,bf):
		return false
	var delta := b-a
	if delta.length_squared() > radius*radius:
		return false
	var steps: int = maxi(absi(delta.x),absi(delta.y))
	for i in range(1,steps):
		var pixel := a+Vector2i(roundi(float(delta.x)*i/steps),roundi(float(delta.y)*i/steps))
		if not Movement.walkable(pixel,af):
			return false
	return true

func compare(a: Vector2i, af: int, b: Vector2i, bf: int, radius: int) -> void:
	var expected := reference(a,af,b,bf,radius)
	var actual := Sense.can_sense(a,af,b,bf,radius)
	checks += 1
	if expected:
		seen += 1
	else:
		blocked += 1
	if expected != actual:
		failures += 1
		if failures <= 10:
			push_error("FAIL: perception mismatch %s/%d -> %s/%d radius %d" % [a,af,b,bf,radius])

func _initialize() -> void:
	# Dense edge sampling at the building rectangle and its clearance,
	# entrances, partition and stairs, on both floors.
	var points: Array[Vector2i] = []
	for x in [100,107,108,109,111,112,123,124,128,184,188,208,228,232,236,288,292,303,304,307,308,309,320]:
		for y in [100,107,108,109,124,128,188,196,200,228,252,260,271,272,276,277,280]:
			points.append(Vector2i(x,y))
	for i in range(points.size()):
		for offset in [0,1,17,59,127]:
			var b: Vector2i = points[(i+offset)%points.size()]
			for f in [0,1]:
				compare(points[i],f,b,f,256)
	# Seeded pairs across every chunk; negative coordinates and boundaries.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2701
	for i in range(4096):
		var a := Vector2i(rng.randi_range(Terrain.MIN_PIXEL-5,Terrain.MAX_PIXEL+5),rng.randi_range(Terrain.MIN_PIXEL-5,Terrain.MAX_PIXEL+5))
		var b := a+Vector2i(rng.randi_range(-260,260),rng.randi_range(-260,260))
		var f: int = i%2
		compare(a,f,b,f if i%5 != 0 else 1-f,rng.randi_range(0,256))
	for c in range(Terrain.MIN_CHUNK+1,Terrain.MAX_CHUNK+1):
		var x: int = c*Terrain.CHUNK_SIZE
		compare(Vector2i(x-8,32),0,Vector2i(x+8,32),0,256)
		compare(Vector2i(32,x-8),0,Vector2i(32,x+8),0,256)
	compare(Vector2i(32,32),0,Vector2i(32,32),0,-1)
	compare(Vector2i(32,32),0,Vector2i(32,32),0,257)
	if seen == 0 or blocked == 0:
		failures += 1
	print("OZ_PERCEPTION_EQUIVALENCE_TESTS: %d checks, %d failures" % [checks,failures])
	print("OZ_PERCEPTION_EQUIVALENCE_CASES: visible=%d blocked=%d" % [seen,blocked])
	if failures == 0:
		print("OZ_PERCEPTION_EQUIVALENCE_PASS")
	quit(0 if failures == 0 else 1)
