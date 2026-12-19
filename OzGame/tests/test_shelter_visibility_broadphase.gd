extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
const Construction = preload("res://shelter/construction.gd")
const NONE := Vector3i(0,0,-1)
const GATE := Vector3i(10,3,0)
var checks := 0
var failures := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

# Previous unaccelerated line contract, including rounded pixel samples,
# endpoint checks, half-open grown tile footprints and the ignored cell.
func original_line(site: RefCounted, origin: Vector2i, target: Vector2i, floor: int, ignore: Vector3i) -> bool:
	if floor != 0 or site.structure_count() == 0:
		return true
	var delta := target-origin
	var steps := maxi(absi(delta.x),absi(delta.y))
	for i in range(steps+1):
		var point := origin
		if steps > 0:
			point += Vector2i(roundi(float(delta.x)*i/steps),roundi(float(delta.y)*i/steps))
		if site.blocked_at(point,floor,Movement.RADIUS,ignore):
			return false
	return true

func compare_line(site: RefCounted, a: Vector2i, b: Vector2i, floor: int, ignore: Vector3i) -> void:
	check(site._clear_line(a,b,floor,ignore) == original_line(site,a,b,floor,ignore),
		"reference line %s -> %s floor=%d ignore=%s" % [a,b,floor,ignore])

func sweep(site: RefCounted, cells: Array, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Sweep fractional-tile positions at all four expanded edges and corners,
	# reversing endpoints, varying slope and exercising exact endpoint contact.
	for cell in cells:
		var center := Placement.center(cell)
		for dx in [-21,-20,-19,-16,-1,0,15,16,19,20,21]:
			for dy in [-21,-20,-19,-16,0,15,16,19,20,21]:
				var a := center+Vector2i(dx,dy)
				compare_line(site,a,a,0,NONE)
				compare_line(site,a,center+Vector2i(31,24),0,NONE)
				compare_line(site,center+Vector2i(31,24),a,0,cell)
	# Deterministic mixed rays, deliberately including negative tile coordinates,
	# blocked and clear areas, open gates, ignored blockers and upstairs queries.
	for i in range(1200):
		var cell: Vector3i = cells[i % cells.size()]
		var a := Placement.center(cell)+Vector2i(rng.randi_range(-120,120),rng.randi_range(-120,120))
		var b := a+Vector2i(rng.randi_range(-128,128),rng.randi_range(-128,128))
		compare_line(site,a,b,1 if i%17==0 else 0,cell if i%5==0 else NONE)
		if i%10==0:
			compare_line(site,b,a,0,NONE)
	for a in [Vector2i(Terrain.MIN_PIXEL-1,0),Vector2i(Terrain.MAX_PIXEL,0),Vector2i(0,Terrain.MIN_PIXEL-1),Vector2i(0,Terrain.MAX_PIXEL)]:
		var b := Vector2i(clampi(a.x,Terrain.MIN_PIXEL,Terrain.MAX_PIXEL-1),clampi(a.y,Terrain.MIN_PIXEL,Terrain.MAX_PIXEL-1))
		compare_line(site,a,b,0,NONE)
		compare_line(site,b,a,0,NONE)
		compare_line(site,a,b,1,NONE)

func _initialize() -> void:
	var actors = Registry.new()
	var site = Placement.new()
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(Vector2i(336,80)) == 1 and actors.bind_player(1),"player")
	check(site.configure(actors),"topology")
	var cells: Array = [GATE]
	# Use actual permitted cells in negative and positive chunks, away from owner.
	for anchor in [Vector2i(-28,-28),Vector2i(-14,4),Vector2i(16,-25),Vector2i(18,21)]:
		for y in range(anchor.y,anchor.y+8):
			for x in range(anchor.x,anchor.x+8):
				var cell := Vector3i(x,y,0)
				if Placement.allowed_cell(cell) and not cells.has(cell):
					cells.append(cell)
					break
			if cells.size() >= 5:
				break
	check(cells.size()>=5 and Placement.allowed_cell(GATE),"mixed positive/negative cells")
	var rows: Dictionary = {}
	for i in range(cells.size()):
		var kind: String = ["gate","wall","barricade"][i%3]
		rows[cells[i]] = {"kind":kind,"hp":Construction.MAX_HP[kind],"open":kind=="gate" and i!=0}
	sweep(site,cells,601)
	check(site.restore_structures(rows,{"containers":[]}),"validated fixture restored")
	var initial: Dictionary = site.durability_view()
	sweep(site,cells,602)
	check(site.durability_view()==initial,"queries cannot mutate structures")
	var a := Vector2i(336,80)
	var b := Vector2i(336,144)
	check(not site._clear_line(a,b,0,NONE),"closed gate occludes")
	check(site._clear_line(a,b,0,GATE),"interaction ignores only selected gate")
	check(site.set_gate(GATE,true) and site._clear_line(a,b,0,NONE),"open gate immediately clears")
	sweep(site,cells,603)
	check(site.set_gate(GATE,false) and not site._clear_line(a,b,0,NONE),"closed gate immediately blocks")
	check(site.damage_structure(GATE,150) and site._clear_line(a,b,0,NONE),"destroyed gate clears immediately")
	sweep(site,cells,604)
	var restored = Placement.new()
	check(restored.configure(actors) and restored.restore_structures(site.durability_view(),{"containers":[]}),"second site restored")
	sweep(restored,cells,605)
	print("OZ_SHELTER_VISIBILITY_BROADPHASE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures==0:
		print("OZ_SHELTER_VISIBILITY_BROADPHASE_PASS")
	quit(0 if failures==0 else 1)
