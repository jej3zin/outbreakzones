extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Containers = preload("res://survival/container_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")
const ORIGIN := Vector2i(336,80)
const A := Vector3i(10,3,0)
const B := Vector3i(12,3,0)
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

func fixture(day: int, bounds: Rect2i = Rect2i(10,2,2,3)) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var bases = Bases.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var upkeep = Maintenance.new()
	var farm = Farm.new()
	check(clock.restore({"schema":1,"day_index":day,"tick_of_day":Clock.TICKS_PER_DAY-1}),"clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(ORIGIN) == 1 and actors.bind_player(1),"owner")
	check(bases.configure(actors) and site.configure(actors) and supplies.configure(actors,40000,50000),"domains")
	check(supplies.seed_container(ORIGIN,0,40000,50000,{"food":20,"water":20,"wood":2,"scrap":1}) == 1 and supplies.seed_container(Placement.center(Vector3i(11,4,0)),0,1000,1000,{}) == 2 and supplies.seal(),"source and empty topology")
	check(upkeep.configure(clock,actors,bases,site,supplies),"upkeep")
	check(farm.configure(clock,actors,bases,site,upkeep) and not farm.configure(clock,actors,bases,site,upkeep),"single initialization")
	check(bases.create_base(bounds) == 1,"first base")
	check(supplies.take(1,1,"food",20) and supplies.take(1,1,"water",20) and supplies.take(1,1,"wood",2) and supplies.take(1,1,"scrap",1),"take resources")
	return {"clock":clock,"actors":actors,"bases":bases,"site":site,"supplies":supplies,"upkeep":upkeep,"farm":farm}

func advance(f: Dictionary) -> bool:
	var clock: RefCounted = f["clock"]
	if not clock.advance_ticks(Clock.TICKS_PER_DAY-clock.tick_of_day()):
		return false
	check(not f["farm"].process_day(),"maintenance must settle first")
	return f["upkeep"].process_day() and f["farm"].process_day()

# Independently compute the expected daily environmental effect.
func expected(row: Dictionary,day: int) -> Dictionary:
	var out: Dictionary = row.duplicate(true)
	if out["planted_day"] == day:
		return out
	var wet: int = out["moisture"]
	for i in range(6):
		var weather: Dictionary = Climate.sample(day,i*14400,Terrain.SEED)
		if weather["weather"] == Climate.Weather.RAIN:
			wet += 1
	wet = mini(4,wet)
	if wet == 0:
		out["dry_days"] += 1
		return {} if out["dry_days"] >= 3 else out
	var temp: int = Climate.sample(day,43200,Terrain.SEED)["temperature_c"]
	out["dry_days"] = 0
	if temp in range(12,31):
		out["growth"] = mini(3,out["growth"]+1)
	out["moisture"] = maxi(0,wet-(2 if temp >= 25 else 1))
	return out

func _initialize() -> void:
	var f: Dictionary = fixture(0)
	var clock: RefCounted = f["clock"]
	var actors: RefCounted = f["actors"]
	var bases: RefCounted = f["bases"]
	var site: RefCounted = f["site"]
	var supplies: RefCounted = f["supplies"]
	var upkeep: RefCounted = f["upkeep"]
	var farm: RefCounted = f["farm"]
	var foreign = Bases.new()
	check(foreign.configure(actors) and not Farm.new().configure(clock,actors,foreign,site,upkeep),"foreign territory refused")
	check(not farm.plant(1,A),"no free planting")
	check(upkeep.transfer(1,"food",19,true),"stock food")
	var stock_before: Dictionary = upkeep.snapshot()
	check(not farm.plant(1,A) and upkeep.snapshot() == stock_before,"no partial debit if water missing")
	check(upkeep.transfer(1,"water",10,true),"stock water")
	check(site.build(supplies,Vector3i(11,3,0),"barricade"),"real structure")
	stock_before = upkeep.snapshot()
	check(not farm.plant(1,Vector3i(11,3,0)) and not farm.plant(1,Vector3i(11,4,0)) and not farm.plant(1,Vector3i(10,2,0)) and not farm.plant(1,Vector3i(10,3,1)) and not farm.plant(1,B) and not farm.plant(1,"wrong") and upkeep.snapshot() == stock_before,"structure, static container, road, floor, territory and type denied")
	check(farm.plant(1,A) and upkeep.stock_view(1)["counts"] == {"food":18,"water":9},"actual seed proxy and water")
	check(not farm.plant(1,A) and not farm.harvest(1,A),"duplicate and immature harvest")
	check(farm.water(1,A) and farm.plot_view(A)["moisture"] == 4 and upkeep.stock_view(1)["counts"]["water"] == 8,"irrigation debit")
	stock_before = upkeep.snapshot()
	check(not farm.water(1,A) and upkeep.snapshot() == stock_before,"saturated irrigation atomic")
	clock.set_paused(true)
	check(not farm.water(1,A) and not farm.harvest(1,A) and not farm.process_day(),"pause")
	clock.set_paused(false)
	check(walk_to(actors,Vector2i(400,80)) and bases.create_base(Rect2i(12,2,1,2)) == 2,"second base")
	check(not farm.water(1,A) and not farm.plant(1,B),"remote ownership")
	check(upkeep.transfer(2,"food",1,true) and upkeep.transfer(2,"water",1,true) and farm.plant(2,B),"separate resources")
	check(upkeep.stock_view(2)["counts"].is_empty() and not farm.water(2,B),"water scarcity")
	check(bases.abandon(2) and not farm.water(2,B) and not farm.harvest(2,B),"abandoned authority")
	check(advance(f) and not farm.process_day(),"exact midnight once")
	check(farm.plot_view(A)["growth"] == 0 and farm.plot_view(B)["growth"] == 0,"no partial-day growth")
	var saved: Dictionary = farm.snapshot()
	var clone = Farm.new()
	check(clone.configure(clock,actors,bases,site,upkeep) and clone.restore(saved) and clone.snapshot() == saved,"detached restore")
	var view: Dictionary = farm.plot_view(A)
	view["growth"] = 999
	check(farm.snapshot() == saved,"detached projection")
	for mode in range(13):
		var bad: Dictionary = saved.duplicate(true)
		match mode:
			0: bad["schema"] = 2
			1: bad["day"] = -1
			2: bad["plots"][0]["base_id"] = 99
			3: bad["plots"][1]["cell"] = A
			4: bad["plots"].reverse()
			5: bad["plots"][0]["cell"] = Vector3i(11,3,0)
			6: bad["plots"][0]["cell"] = Vector3i(11,4,0)
			7: bad["plots"][0]["growth"] = 1
			8: bad["plots"][0]["moisture"] = 5
			9: bad["plots"][0]["dry_days"] = 3
			10: bad["plots"][0]["planted_day"] = 2
			11: bad["plots"][0]["moisture"] = "4"
			12: bad["plots"][0]["extra"] = true
		check(not clone.restore(bad) and clone.snapshot() == saved,"atomic invalid snapshot %d" % mode)
	for day in range(1,4):
		var expected_a: Dictionary = expected(farm.plot_view(A),day)
		var expected_b: Dictionary = expected(farm.plot_view(B),day)
		check(advance(f) and clone.process_day(),"advance both candidates")
		check(farm.plot_view(A) == expected_a and farm.plot_view(B) == expected_b and farm.snapshot() == clone.snapshot(),"climate and deterministic continuation")
	check(farm.plot_view(A)["growth"] == 3 and farm.plot_view(B)["growth"] == 3,"maturity even if abandoned")
	check(not farm.harvest(2,B) and bases.occupy(2),"cannot harvest abandoned plot")
	check(farm.harvest(2,B) and upkeep.stock_view(2)["counts"] == {"food":3} and not farm.harvest(2,B),"exact production, no duplicate")
	check(walk_to(actors,ORIGIN) and bases.occupy(1),"reclaim first base")
	var mature: Dictionary = farm.snapshot()
	stock_before = upkeep.snapshot()
	check(not farm.harvest(1,A) and farm.snapshot() == mature and upkeep.snapshot() == stock_before,"stock capacity preserves ripe crop")
	check(upkeep.transfer(1,"food",1,false) and farm.harvest(1,A) and upkeep.stock_view(1)["counts"]["food"] == 20 and not farm.harvest(1,A),"harvest after space freed")
	check(actors.mark_dead(1) and not farm.plant(1,A),"dead owner")
	check(clock.advance_ticks(Clock.TICKS_PER_DAY+1) and upkeep.process_day() and not farm.process_day() and farm.snapshot().is_empty(),"late day rejected")

	# Known deterministic winter drought: days 279 through 283 have no rain.
	var drought: Dictionary = fixture(278)
	var df: RefCounted = drought["farm"]
	var du: RefCounted = drought["upkeep"]
	check(du.transfer(1,"food",1,true) and du.transfer(1,"water",1,true) and df.plant(1,A),"winter crop")
	check(advance(drought),"skip partial planting day")
	for day in range(279,284):
		var previous: Dictionary = df.plot_view(A)
		var result: Dictionary = expected(previous,day)
		check(advance(drought) and df.plot_view(A) == result,"drought and cold %d" % day)
	check(df.plot_view(A).is_empty() and du.stock_view(1)["counts"].is_empty(),"dry crop lost, no free refund")
	# Rainy winter noon is below the provisional growth threshold.
	var cold_day: int = -1
	for day in range(274,365):
		if Climate.sample(day,43200,Terrain.SEED)["temperature_c"] < 12:
			cold_day = day
			break
	check(cold_day > 0,"cold climate fixture")
	var cold: Dictionary = fixture(cold_day-1)
	var cf: RefCounted = cold["farm"]
	var cu: RefCounted = cold["upkeep"]
	check(cu.transfer(1,"food",1,true) and cu.transfer(1,"water",1,true) and cf.plant(1,A) and advance(cold) and advance(cold),"settle cold wet day")
	check(cf.plot_view(A)["growth"] == 0 and cf.plot_view(A)["dry_days"] == 0 and cf.plot_view(A)["moisture"] >= 1,"cold inhibits growth without killing wet crop")
	# Capacity checks with real terrain and a wider single base.
	var large: Dictionary = fixture(0,Rect2i(10,2,4,12))
	var lf: RefCounted = large["farm"]
	var lu: RefCounted = large["upkeep"]
	var la: RefCounted = large["actors"]
	check(lu.transfer(1,"food",2,true) and lu.transfer(1,"water",2,true),"capacity fixture stock")
	check(walk_to(la,Placement.center(A)) and not lf.plant(1,A) and walk_to(la,ORIGIN),"actor clearance")
	check(not lf.plant(1,Vector3i(10,6,0)),"out of reach")
	var rows: Array = []
	for y in range(3,14):
		for x in range(10,14):
			var cell := Vector3i(x,y,0)
			if cell != A and lu.crop_cell_available(cell) and rows.size() < 17:
				rows.append({"cell":cell,"base_id":1,"growth":0,"moisture":2,"dry_days":0,"planted_day":0})
	check(rows.size() == 17,"valid terrain for cap")
	var too_many: Dictionary = {"schema":1,"day":0,"plots":rows}
	check(not lf.restore(too_many),"per-base bound on restore")
	var oversized: Array = []
	oversized.resize(Farm.MAX_PLOTS+1)
	check(not lf.restore({"schema":1,"day":0,"plots":oversized}),"global bound before decode")
	rows.pop_back()
	check(lf.restore({"schema":1,"day":0,"plots":rows}),"maximum valid per-base state")
	stock_before = lu.snapshot()
	check(not lf.plant(1,A) and lu.snapshot() == stock_before,"no charge at plot limit")

	print("OZ_SHELTER_BASE_AGRICULTURE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_BASE_AGRICULTURE_PASS")
	quit(0 if failures == 0 else 1)
