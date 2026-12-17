extends SceneTree
const Construction = preload("res://shelter/construction.gd")
const Inventory = preload("res://survival/inventory.gd")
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
	var site = Construction.new()
	var pack = Inventory.new()
	var a := Vector3i(1,1,0)
	var b := Vector3i(2,1,0)
	var c := Vector3i(3,1,0)
	check(site.configure([a,b,c]) and pack.configure(100000,100000), "setup")
	check(pack.apply({"wood":9,"stone":3,"scrap":4}), "fixture")
	check(site.build(pack,a,"barricade") and site.build(pack,b,"wall") and site.build(pack,c,"gate"), "all kinds")
	check(site.health_at(a) == 100 and site.health_at(b) == 200 and site.health_at(c) == 150, "kind specific HP")
	var before: Dictionary = pack.snapshot()
	var state: Dictionary = site.durability_view()
	check(not site.repair(pack,a) and pack.snapshot() == before, "full HP no debit")
	for amount in [0,-1,1.0,true,1001]:
		check(not site.damage(a,amount) and site.durability_view() == state, "invalid damage atomic")
	for days in [0,-1,1.0,true,366]:
		check(not site.wear_days(days) and site.durability_view() == state, "invalid wear atomic")
	check(site.damage(a,40) and site.health_at(a) == 60, "damage")
	check(site.repair(pack,a) and site.health_at(a) == 85 and pack.quantity("wood") == 0, "repair costs wood")
	before = pack.snapshot()
	check(not site.repair(pack,a) and site.health_at(a) == 85 and pack.snapshot() == before, "no free repair")
	check(site.damage(b,1) and site.repair(pack,b) and site.health_at(b) == 200 and pack.quantity("stone") == 0, "repair clamps")
	check(site.damage(c,50) and site.repair(pack,c) and site.health_at(c) == 125 and pack.quantity("scrap") == 0, "gate repair")
	check(site.wear_days(10) and site.health_at(a) == 65 and site.health_at(b) == 180 and site.health_at(c) == 105, "deterministic wear")
	var copy: Dictionary = site.durability_view()
	copy[a]["hp"] = 999
	check(site.health_at(a) == 65, "detached durability")
	check(site.damage(a,65) and site.kind_at(a).is_empty() and site.health_at(a) == 0, "destroy and free cell")
	check(not site.repair(pack,a) and pack.snapshot()["counts"].is_empty(), "destroyed structure not repaired or refunded")
	check(pack.apply({"wood":2,"scrap":1}) and site.build(pack,a,"barricade") and site.health_at(a) == 100, "rebuild fresh")
	check(site.wear_days(365) and site.snapshot().is_empty() and site.durability_view().is_empty(), "long wear removes all")

	var clock = Clock.new()
	var actors = Registry.new()
	var cell := Vector3i(10,3,0)
	var pixel := Vector2i(336,80)
	check(actors.configure([120,120,120,120],10000,2701), "actors")
	check(actors.spawn_at(pixel) == 1 and actors.bind_player(1), "owner")
	var supplies = Containers.new()
	check(supplies.configure(actors,12000,16000), "pack")
	check(supplies.seed_container(pixel,0,12000,16000,{"wood":3,"scrap":1}) == 1 and supplies.seal(), "source")
	var session = Session.new()
	var placement = Placement.new()
	check(session.configure(clock,actors,supplies) and placement.configure(actors), "session")
	check(session.take(1,"wood",3) and session.take(1,"scrap",1), "loot")
	check(session.build_shelter(placement,cell,"barricade") and placement.damage_structure(cell,50), "live damage")
	before = supplies.snapshot()
	clock.set_paused(true)
	check(not session.repair_shelter(placement,cell) and supplies.snapshot() == before, "paused no repair")
	clock.set_paused(false)
	check(session.repair_shelter(placement,cell) and placement.durability_view()[cell]["hp"] == 75, "live repair")
	check(supplies.pack_view(1)["counts"].is_empty(), "actual pack debited")
	check(not session.repair_shelter(placement,cell), "no materials")
	check(actors.mark_dead(1) and not session.repair_shelter(placement,cell), "dead owner blocked")
	print("OZ_SHELTER_DURABILITY_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_DURABILITY_PASS")
	quit(0 if failures == 0 else 1)
