extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Containers = preload("res://survival/container_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Power = preload("res://shelter/base_power.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")
const SLOT_TICKS: int = 18000
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	for i in range(64):
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		if pixel == target:
			return true
		var delta := target-pixel
		if not actors.sync_player_position(pixel+Vector2i(clampi(delta.x,-8,8),clampi(delta.y,-8,8)),0):
			return false
	return false

func next_slot(clock: RefCounted, upkeep: RefCounted, power: RefCounted) -> bool:
	var day: int = clock.day_index()
	if not clock.advance_ticks(SLOT_TICKS-clock.tick_of_day()%SLOT_TICKS):
		return false
	if day != clock.day_index():
		check(not power.process_slot(),"midnight requires ordinary upkeep first")
		if not upkeep.process_day():
			return false
	return power.process_slot()

# Independent oracle, based on the same pure world climate.
func sunlight(slot: int) -> int:
	var phase: int = slot%6
	if phase < 2 or phase > 4:
		return 0
	@warning_ignore("integer_division")
	var day: int = slot/6
	var weather: int = Climate.sample(day,phase*14400,Terrain.SEED)["weather"]
	return [12,6,3,3][weather]

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var bases = Bases.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var upkeep = Maintenance.new()
	var power = Power.new()
	var origin := Vector2i(336,80)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":3*SLOT_TICKS-1}),"one tick before noon")
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(origin) == 1 and actors.bind_player(1),"owner")
	check(bases.configure(actors) and site.configure(actors) and supplies.configure(actors,40000,50000),"domains")
	check(supplies.seed_container(origin,0,40000,50000,{"wood":4,"scrap":12}) == 1 and supplies.seal(),"source")
	check(upkeep.configure(clock,actors,bases,site,supplies),"upkeep")
	check(power.configure(clock,bases,upkeep) and not power.configure(clock,bases,upkeep),"one initialization")
	var foreign = Bases.new()
	check(foreign.configure(actors) and not Power.new().configure(clock,foreign,upkeep),"foreign territory refused")
	check(bases.create_base(Rect2i(10,2,1,2)) == 1,"first base")
	check(power.grid_view(1)["installed"] == 0 and power.grid_view(99).is_empty(),"valid empty projection")
	check(not power.install(1,Power.Device.SOLAR) and power.snapshot()["grids"].is_empty(),"no free infrastructure")
	check(supplies.take(1,1,"wood",4) and supplies.take(1,1,"scrap",12),"actual source transfers")
	check(upkeep.transfer(1,"scrap",6,true) and upkeep.transfer(1,"wood",1,true),"stock first base")
	var before: Dictionary = upkeep.snapshot()
	check(not upkeep.consume_base_materials(1,{"scrap":-1}) and not upkeep.consume_base_materials(1,{"wood":1,"scrap":99}) and upkeep.snapshot() == before,"invalid cost atomic")
	check(power.install(1,Power.Device.LAMP) and power.install(1,Power.Device.SOLAR) and power.install(1,Power.Device.BATTERY),"install grid")
	check(upkeep.stock_view(1)["counts"].is_empty() and supplies.pack_view(1)["counts"] == {"wood":3,"scrap":6},"exact local stock debit")
	check(not power.install(1,Power.Device.LAMP) and not power.install(1,7) and not power.install(1,"solar"),"invalid and duplicate device")
	check(power.grid_view(1)["active"] == 0 and power.grid_view(1)["charge"] == 0,"pending until next full slot")
	check(not power.process_slot(),"cannot settle same slot")
	clock.set_paused(true)
	check(not power.set_lamp(1,true) and not power.process_slot(),"pause")
	clock.set_paused(false)
	check(walk_to(actors,Vector2i(400,80)) and bases.create_base(Rect2i(12,2,1,2)) == 2,"second base")
	check(not power.set_lamp(1,true) and not power.install(1,Power.Device.SOLAR),"remote command refused")
	check(upkeep.transfer(2,"wood",1,true) and upkeep.transfer(2,"scrap",4,true),"separate stock")
	check(power.install(2,Power.Device.SOLAR) and power.install(2,Power.Device.LAMP) and power.set_lamp(2,true),"direct solar grid")
	check(not power.install(2,Power.Device.BATTERY) and not power.set_lamp(2,true),"no resources or duplicate toggle")
	check(upkeep.stock_view(2)["counts"].is_empty() and power.grid_view(2)["charge"] == 0,"no stock credit")
	check(next_slot(clock,upkeep,power) and not power.process_slot(),"exact boundary")
	check(power.grid_view(1)["active"] == 7 and power.grid_view(2)["active"] == 5 and power.grid_view(1)["generated"] == 0,"no retroactive production")
	var expected_charge: int = 0
	for slot in range(3,5):
		var generated: int = sunlight(slot)
		check(next_slot(clock,upkeep,power),"daylight boundary %d" % slot)
		expected_charge = mini(Power.BATTERY_CAPACITY,expected_charge+generated)
		check(power.grid_view(1)["generated"] == generated and power.grid_view(1)["charge"] == expected_charge and not power.grid_view(1)["served"],"battery charges with lamp off")
		check(power.grid_view(2)["generated"] == generated and power.grid_view(2)["served"] == (generated >= Power.LAMP_DEMAND) and power.grid_view(2)["charge"] == 0,"direct lamp, no storage")
	check(walk_to(actors,origin) and power.set_lamp(1,true) and bases.abandon(1),"leave lamp requested in abandoned grid")
	check(not power.set_lamp(1,false) and not power.install(1,Power.Device.BATTERY),"abandoned controls unavailable")
	check(next_slot(clock,upkeep,power),"midnight settlement")
	check(power.grid_view(1)["enabled"] and not power.grid_view(1)["served"] and power.grid_view(1)["charge"] == expected_charge,"toggle cannot retroactively drain")
	check(next_slot(clock,upkeep,power),"night with battery")
	var served: bool = expected_charge >= Power.LAMP_DEMAND
	expected_charge -= Power.LAMP_DEMAND if served else 0
	check(power.grid_view(1)["served"] == served and power.grid_view(1)["charge"] == expected_charge and power.grid_view(2)["generated"] == 0 and not power.grid_view(2)["served"],"night source checked independently")
	check(bases.occupy(1),"reclaim grid")
	var saved: Dictionary = power.snapshot()
	var clone = Power.new()
	check(clone.configure(clock,bases,upkeep) and clone.restore(saved) and clone.snapshot() == saved,"exact independent restore")
	var projection: Dictionary = power.grid_view(1)
	projection["charge"] = 999
	check(power.snapshot() == saved,"detached view")
	for mode in range(12):
		var bad: Dictionary = saved.duplicate(true)
		match mode:
			0: bad["schema"] = 2
			1: bad["slot"] = 999
			2: bad["grids"][0]["id"] = 99
			3: bad["grids"][1]["id"] = 1
			4: bad["grids"][0]["installed"] = 8
			5: bad["grids"][0]["active"] = -1
			6: bad["grids"][0]["charge"] = 25
			7: bad["grids"][1]["charge"] = 1
			8: bad["grids"][0]["generated"] = 12
			9: bad["grids"][0]["enabled"] = 1
			10: bad["grids"][0]["extra"] = true
			11: bad["grids"][0]["installed"] = 0
		check(not clone.restore(bad) and clone.snapshot() == saved,"atomic malformed grid %d" % mode)
	# Disable the first lamp to exercise the bounded battery, then compare
	# independent interval arithmetic across multiple calendar days.
	check(power.set_lamp(1,false) and clone.set_lamp(1,false),"switch off")
	var capped: bool = false
	for slot in range(7,20):
		var expected_generation: int = sunlight(slot)
		# The requested-off command becomes active at the next boundary.
		var expected_served: bool = slot == 7 and expected_charge+expected_generation >= Power.LAMP_DEMAND
		var total: int = expected_charge+expected_generation-(Power.LAMP_DEMAND if expected_served else 0)
		expected_charge = mini(total,Power.BATTERY_CAPACITY)
		capped = capped or total > Power.BATTERY_CAPACITY
		check(next_slot(clock,upkeep,power) and clone.process_slot(),"advance both candidates")
		var row: Dictionary = power.grid_view(1)
		check(row["charge"] == expected_charge and row["served"] == expected_served and row["generated"] == expected_generation and power.snapshot() == clone.snapshot(),"deterministic continuation")
	check(capped and power.grid_view(1)["charge"] <= Power.BATTERY_CAPACITY,"surplus bounded")
	check(power.set_lamp(1,true) and actors.mark_dead(1) and not power.set_lamp(1,false),"dead owner denied")
	check(clock.advance_ticks(SLOT_TICKS+1) and power.snapshot().is_empty() and not power.process_slot(),"late boundary rejected")
	check(clock.advance_ticks(SLOT_TICKS-1) and not power.process_slot(),"missed boundary cannot silently skip")
	print("OZ_SHELTER_BASE_POWER_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_BASE_POWER_PASS")
	quit(0 if failures == 0 else 1)
