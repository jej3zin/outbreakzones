extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Placement = preload("res://shelter/placement.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var a := Vector3i(10, 3, 0)
	var b := Vector3i(11, 3, 0)
	var c := Vector3i(10, 4, 0)
	var player := Vector2i(336, 80)
	check(actors.configure([120,120,120,120],10000,2701), "actors")
	check(actors.spawn_at(player) == 1 and actors.bind_player(1), "player")
	check(actors.spawn_at(Placement.center(b)) == 2, "occupant")
	var supplies = Containers.new()
	check(supplies.configure(actors,5000,5000), "pack")
	check(supplies.seed_container(player,0,5000,5000,{"wood":2,"scrap":1}) == 1, "source")
	check(supplies.seed_container(Placement.center(c),0,5000,5000,{}) == 2 and supplies.seal(), "empty source")
	var session = Session.new()
	check(session.configure(clock,actors,supplies), "session")
	var site = Placement.new()
	check(not site.configure(null) and site.configure(actors) and not site.configure(actors), "trusted topology once")
	check(Placement.allowed_cell(a) and Placement.allowed_cell(b) and Placement.allowed_cell(c), "ground fixture")
	for cell in [Vector3i(0,0,0),Vector3i(2,3,0),Vector3i(5,5,0),Vector3i(10,3,1),Vector3i(999999,0,0)]:
		check(not Placement.allowed_cell(cell), "road, sidewalk, building, upper or bounds")
	check(site.can_place(supplies,a), "clear reachable cell")
	check(not site.can_place(supplies,b), "actor occupancy")
	check(not site.can_place(supplies,c), "empty source occupancy")
	check(not site.can_place(supplies,Vector3i(12,3,0)), "out of reach")
	check(not site.can_place(supplies,Vector2i(10,3)), "invalid type")
	var before: Dictionary = supplies.snapshot()
	check(not session.build_shelter(site,a,"barricade") and supplies.snapshot() == before and site.snapshot().is_empty(), "no free build")
	check(session.take(1,"wood",2) and session.take(1,"scrap",1), "real loot")
	before = supplies.snapshot()
	clock.set_paused(true)
	check(not session.build_shelter(site,a,"barricade") and supplies.snapshot() == before, "paused")
	clock.set_paused(false)
	check(not session.build_shelter(site,b,"barricade") and not session.build_shelter(site,c,"barricade") and supplies.snapshot() == before, "occupied no debit")
	check(session.build_shelter(site,a,"barricade"), "build with live inventory")
	check(supplies.pack_view(1)["counts"].is_empty() and site.snapshot().get(a) == "barricade", "exact debit and placement")
	before = supplies.snapshot()
	check(not session.build_shelter(site,a,"barricade") and supplies.snapshot() == before, "duplicate no debit")
	var foreign = Registry.new()
	check(foreign.configure([120,120,120,120],10000,2701) and foreign.spawn_at(player) == 1 and foreign.bind_player(1), "foreign owner")
	var other = Placement.new()
	check(other.configure(foreign) and not session.build_shelter(other,a,"wall"), "foreign registry")
	check(actors.mark_dead(1) and not session.build_shelter(site,c,"wall"), "dead owner")
	print("OZ_SHELTER_PLACEMENT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_PLACEMENT_PASS")
	quit(0 if failures == 0 else 1)
