extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Containers = preload("res://survival/container_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted, target: Vector2i) -> bool:
	for i in range(64):
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		if pixel == target:
			return true
		var delta := target-pixel
		if not actors.sync_player_position(pixel+Vector2i(clampi(delta.x,-8,8),clampi(delta.y,-8,8)),0):
			return false
	return false

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var bases = Bases.new()
	var upkeep = Maintenance.new()
	var origin := Vector2i(336,80)
	var a := Vector3i(10,3,0)
	var b := Vector3i(11,3,0)
	var c := Vector3i(12,3,0)
	var d := Vector3i(13,3,0)
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(origin) == 1 and actors.bind_player(1),"owner")
	check(bases.configure(actors) and site.configure(actors) and supplies.configure(actors,40000,50000),"domains")
	check(supplies.seed_container(origin,0,40000,50000,{"wood":12,"scrap":4}) == 1 and supplies.seal(),"source")
	check(upkeep.configure(clock,actors,bases,site,supplies) and not upkeep.configure(clock,actors,bases,site,supplies),"bind once")
	check(bases.create_base(Rect2i(10,2,2,2)) == 1,"base a")
	check(upkeep.stock_view(1)["counts"].is_empty() and upkeep.stock_view(99).is_empty(),"empty valid stock only")
	check(supplies.take(1,1,"wood",12) and supplies.take(1,1,"scrap",4),"actual resources")
	check(site.build(supplies,b,"barricade") and site.build(supplies,a,"barricade"),"reverse insertion order")
	check(upkeep.transfer(1,"wood",1,true),"deposit one repair unit")
	check(upkeep.stock_view(1)["counts"] == {"wood":1} and supplies.pack_view(1)["counts"]["wood"] == 7,"conservation")
	var saved: Dictionary = upkeep.snapshot()
	var pack: Dictionary = supplies.pack_view(1)
	check(not upkeep.transfer(1,"wood",10,true) and not upkeep.transfer(1,"wood",2,false) and not upkeep.transfer(1,"wood",0,true) and not upkeep.transfer(1,"wood",1,1) and not upkeep.transfer(1,"fake",1,true),"invalid transactions")
	check(upkeep.snapshot() == saved and supplies.pack_view(1) == pack,"failed transfer atomic")
	clock.set_paused(true)
	check(not upkeep.transfer(1,"wood",1,true) and not upkeep.process_day(),"pause")
	clock.set_paused(false)
	check(walk_to(actors,Vector2i(400,80)) and bases.create_base(Rect2i(12,2,1,2)) == 2,"second base")
	check(not upkeep.transfer(1,"wood",1,false),"remote access denied")
	check(site.build(supplies,d,"barricade") and site.build(supplies,c,"barricade"),"claimed and unclaimed structures")
	check(upkeep.transfer(2,"wood",2,true) and bases.abandon(2),"stock then abandon")
	check(not upkeep.transfer(2,"wood",1,false),"abandoned inaccessible")
	check(upkeep.stock_view(2)["counts"] == {"wood":2} and upkeep.stock_view(1)["counts"] == {"wood":1},"stock isolation")
	for cell in [a,b,c,d]:
		check(site.damage_structure(cell,30),"damaged structure")
	check(not upkeep.process_day(),"same day refused")
	check(clock.advance_ticks(Clock.TICKS_PER_DAY) and upkeep.snapshot().is_empty() and not upkeep.transfer(2,"wood",1,true),"must process day before commands")
	check(upkeep.process_day() and not upkeep.process_day(),"exactly once")
	check(site.structure_view(a)["hp"] == 93 and site.structure_view(b)["hp"] == 68,"one repair in stable cell order")
	check(site.structure_view(c)["hp"] == 65 and site.structure_view(d)["hp"] == 68,"abandoned faster, unclaimed normal")
	check(upkeep.stock_view(1)["counts"].is_empty() and upkeep.stock_view(2)["counts"] == {"wood":2},"cost consumed only in claimed base")
	check(bases.occupy(2),"reoccupy")
	check(upkeep.transfer(2,"wood",1,false) and supplies.pack_view(1)["counts"]["wood"] == 2,"withdraw actual unit")
	saved = upkeep.snapshot()
	var detached: Dictionary = upkeep.stock_view(2)
	detached["counts"]["wood"] = 999
	check(upkeep.snapshot() == saved,"detached stock")
	var restored = Maintenance.new()
	check(restored.configure(clock,actors,bases,site,supplies) and restored.restore(saved) and restored.snapshot() == saved,"stock roundtrip")
	for mode in range(7):
		var bad: Dictionary = saved.duplicate(true)
		match mode:
			0: bad["schema"] = 2
			1: bad["day"] = 0
			2: bad["stocks"][0]["id"] = 999
			3: bad["stocks"].append(bad["stocks"][0])
			4: bad["stocks"][0]["inventory"]["counts"]["wood"] = 999
			5: bad["stocks"][0]["inventory"]["mass_limit_g"] = 1
			6: bad["stocks"][0]["inventory"]["counts"] = {}
		check(not restored.restore(bad) and restored.snapshot() == saved,"reject invalid snapshot %d" % mode)
	check(clock.advance_ticks(Clock.TICKS_PER_DAY) and upkeep.process_day(),"second day")
	check(site.structure_view(c)["hp"] == 88 and upkeep.stock_view(2)["counts"].is_empty(),"reclaimed repair from retained stock")
	check(site.structure_view(a)["hp"] == 91 and site.structure_view(b)["hp"] == 66,"no free repair")
	check(upkeep.transfer(2,"wood",1,true) and site.damage_structure(c,87),"last HP with stock")
	check(clock.advance_ticks(Clock.TICKS_PER_DAY) and upkeep.process_day(),"third day")
	check(site.structure_view(c).is_empty() and upkeep.stock_view(2)["counts"] == {"wood":1},"destruction never resurrected")
	check(actors.mark_dead(1) and not upkeep.transfer(2,"wood",1,false),"dead owner")
	check(clock.advance_ticks(2*Clock.TICKS_PER_DAY) and not upkeep.process_day(),"missed day rejected")
	print("OZ_SHELTER_BASE_MAINTENANCE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_BASE_MAINTENANCE_PASS")
	quit(0 if failures == 0 else 1)
