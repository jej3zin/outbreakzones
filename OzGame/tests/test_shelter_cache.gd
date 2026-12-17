extends SceneTree
const Construction = preload("res://shelter/construction.gd")
const Placement = preload("res://shelter/placement.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	var construction = Construction.new()
	var cells: Array = []
	var rows: Dictionary = {}
	for i in range(512):
		@warning_ignore("integer_division")
		var cell := Vector3i(i%32,i/32,0)
		cells.append(cell)
		rows[cell] = {"kind":"wall","hp":200,"open":false}
	check(construction.configure(cells) and construction.restore_durability(rows), "512 structure cache fixture")
	var expected: int = construction.geometry_revision()
	var start := Time.get_ticks_usec()
	var copy_count: int = 0
	for i in range(2000):
		copy_count += construction.projection_view().size()
	var snapshot_us: int = Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	var token_count: int = 0
	for i in range(2000):
		if construction.geometry_revision() == expected:
			token_count += construction.structure_count()
	var token_us: int = Time.get_ticks_usec()-start
	check(copy_count == 1024000 and token_count == copy_count, "cache equivalent to unchanged snapshot")
	check(construction.damage(cells[0],1) and construction.geometry_revision() == expected, "partial damage stable")
	check(construction.damage(cells[0],199) and construction.geometry_revision() == expected+1 and construction.structure_count() == 511, "destruction invalidates")
	var registry = Registry.new()
	check(registry.configure([120,120,120,120],10000,2701) and registry.spawn_at(Vector2i(64,32)) == 1 and registry.bind_player(1), "registry")
	var site = Placement.new()
	check(site.configure(registry), "empty site")
	for y in range(16,81,8):
		for x in range(16,97,8):
			var origin := Vector2i(x,y)
			var delta := Vector2i(4,0)
			check(site.can_step(origin,delta,0) == Movement.can_step(origin,delta,0), "empty movement equivalence")
			check(site.can_sense(origin,0,origin+Vector2i(0,32),0,64) == Sense.can_sense(origin,0,origin+Vector2i(0,32),0,64), "empty perception equivalence")
	print("OZ_SHELTER_CACHE_BENCH ",JSON.stringify({"structures":512,"queries":2000,"snapshot_us":snapshot_us,"revision_us":token_us,"scope":"unchanged projection lookup only; not FPS"}))
	print("OZ_SHELTER_CACHE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_CACHE_PASS")
	quit(0 if failures == 0 else 1)
