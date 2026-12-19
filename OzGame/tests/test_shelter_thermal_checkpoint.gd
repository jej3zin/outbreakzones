extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Checkpoint = preload("res://shelter/thermal_checkpoint.gd")
const Previous = preload("res://shelter/food_checkpoint.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Codec = preload("res://shelter/thermal_codec.gd")
const OldCodec = preload("res://shelter/food_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Power = preload("res://shelter/base_power.gd")
const A := Vector3i(10,3,0)
const B := Vector3i(11,3,0)
const C := Vector3i(12,3,0)
const TARGET := Vector2i(336,80)
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	for i in range(256):
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		if pixel == target:
			return true
		var delta := target-pixel
		var step := Vector2i(clampi(delta.x,-8,8),0) if delta.x != 0 else Vector2i(0,clampi(delta.y,-8,8))
		if not actors.sync_player_position(pixel+step,0):
			return false
	return false

func fixture(day: int) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	check(clock.restore({"schema":1,"day_index":day,"tick_of_day":Clock.TICKS_PER_DAY-1}),"clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors,Policy.THERMAL_VERSION)
	check(survival != null and survival.uses_thermal_profile(),"v5 topology")
	check(not survival.take(5,"seed_carrot",1) and survival.take(1,"water",3) and survival.take(1,"food",2),"remote source denied")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL) and survival.take(4,"seed",3),"generic source")
	check(walk_to(actors,Policy.VARIETY_SOURCE_PIXEL) and survival.take(5,"seed_carrot",3) and survival.take(5,"seed_corn",3) and not survival.take(5,"seed_corn",1),"bounded varieties")
	check(survival.deposit(5,"food",1) and not survival.consume("seed_carrot"),"source accepts food; seeds not food")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL) and survival.deposit(4,"seed_carrot",1),"other source holds variety")
	check(walk_to(actors,Vector2i(32,32)) and survival.deposit(1,"seed_corn",1),"original source holds variety")
	check(walk_to(actors,TARGET) and bases.create_base(Rect2i(10,2,3,2)) == 1,"first base")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival) and upkeep.uses_crop_varieties(),"variety stock")
	var grid: RefCounted = survival.create_power(bases)
	check(grid != null and sim.attach_power(grid,survival),"power")
	var farm: RefCounted = survival.create_agriculture(bases,site)
	check(farm != null and sim.attach_agriculture(farm,survival),"farm")
	check(survival.transfer_base_stock(1,"water",3,true) and survival.transfer_base_stock(1,"seed",1,true),"water and generic seed")
	var before: Dictionary = upkeep.snapshot()
	check(not survival.plant_crop(1,A,"seed_carrot") and not survival.plant_crop(1,A,"unknown") and not survival.plant_crop(1,A,7) and upkeep.snapshot() == before,"wrong seed or type no debit")
	check(survival.plant_crop(1,A) and survival.transfer_base_stock(1,"seed_carrot",1,true) and survival.plant_crop(1,B,"seed_carrot"),"pay two species")
	check(walk_to(actors,Vector2i(400,80)) and survival.transfer_base_stock(1,"seed_corn",1,true) and survival.plant_crop(1,C,"seed_corn"),"pay third species")
	check(upkeep.stock_view(1)["counts"].is_empty() and not survival.harvest_crop(1,C),"all costs consumed, no immature yield")
	check(walk_to(actors,Vector2i(464,80)) and bases.create_base(Rect2i(14,2,1,2)) == 2 and survival.transfer_base_stock(2,"seed_corn",1,true),"variant-only stock")
	check(walk_to(actors,TARGET),"return to first base")
	return {"clock":clock,"registry":actors,"simulation":sim,"survival":survival,"site":site,"bases":bases,"maintenance":upkeep,"power":grid,"agriculture":farm,"player":{"id":1,"position":Vector2(TARGET),"zoom":2}}

func capture(world: Dictionary) -> Dictionary:
	return Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

func advance(world: Dictionary) -> bool:
	return world["simulation"].tick_survival(Vector2i.ZERO,world["survival"],Session.Activity.REST,true,false,false)

func lots(item: String, units: int, amount: int) -> Array:
	var result: Array = Foods.empty_lots(item,true)
	result[units-1] = amount
	return result

func inventory_checks() -> void:
	var a = Inventory.new()
	var b = Inventory.new()
	check(a.configure(75000,100000,true,true,true) and b.configure(12000,16000,true,true,false),"thermal stock and pack")
	check(a.apply({"food_carrot":8,"food_corn":8,"food_dried":1,"food":1}),"credit fresh, dried and generic")
	check(a.snapshot()["resident"].is_empty(),"new arrivals not eligible")
	a._settle_food_slot(false)
	check(a.snapshot()["resident"]["food_corn"][33] == 8 and a.snapshot()["freshness"]["food_carrot"][57] == 8,"warm settlement and residency")
	check(a.apply({"food_carrot":1}),"new arrival")
	a._settle_food_slot(true)
	var f: Dictionary = a.snapshot()["freshness"]
	check(f["food_corn"][32] == 8 and f["food_carrot"][56] == 4 and f["food_carrot"][55] == 4 and f["food_carrot"][57] == 1,"12 portions, oldest first, new arrivals warm")
	check(f["food_dried"][235] == 1 and a.quantity("food") == 1 and not a.snapshot()["resident"].has("food_dried"),"dried and generic unaffected by refrigeration")
	check(a.transfer_to(b,"food_carrot",1) and b.transfer_to(a,"food_carrot",1) and a.snapshot()["resident"]["food_carrot"][55] == 3 and a.snapshot()["freshness"]["food_carrot"][55] == 4,"transfer cannot manufacture residence")
	var before: Dictionary = a.snapshot()
	var invalid: Dictionary = before.duplicate(true)
	invalid["resident"]["food_carrot"][55] = 5
	check(not a.restore(invalid) and a.snapshot() == before,"overstated residency rejected atomically")
	check(a.restore(before) and a.snapshot() == before,"exact stock recovery")
	check(a.transfer_to(b,"food_carrot",1),"withdraw aged food")
	invalid = b.snapshot()
	invalid["resident"] = {"food_carrot":lots("food_carrot",56,1)}
	check(not b.restore(invalid) and b.snapshot()["resident"].is_empty(),"pack cannot claim cold residency")
	b._settle_food_slot(true)
	check(b.snapshot()["freshness"]["food_carrot"][53] == 1,"pack always warm")
	var expiry = Inventory.new()
	check(expiry.configure(75000,100000,true,true,true) and expiry.restore({"schema":3,"mass_limit_g":75000,"volume_limit_ml":100000,"counts":{"food_corn":2},"freshness":{"food_corn":lots("food_corn",2,2)},"resident":{"food_corn":lots("food_corn",2,1)}}),"expiry fixture")
	expiry._settle_food_slot(true)
	check(expiry.quantity("food_corn") == 1 and expiry.snapshot()["freshness"]["food_corn"][0] == 1,"cold survivor, warm spoilage")
	expiry._settle_food_slot(false)
	check(expiry.quantity("food_corn") == 0 and expiry.snapshot()["resident"].is_empty(),"outage spoils survivor")

func _initialize() -> void:
	inventory_checks()
	var world: Dictionary = fixture(12)
	var initial: Dictionary = capture(world)
	check(initial.get("schema") == 14,"schema 14 capture")
	if initial.is_empty():
		quit(1)
		return
	var first: Dictionary = Checkpoint.split(initial)
	check(first["lots"].is_empty() and first["fridges"].is_empty(),"no invented cold storage")
	var legacy: Dictionary = first["legacy"]
	var old: Dictionary = Previous.split(legacy)
	var migrated_old: Dictionary = Previous.combine(old["legacy"],[{"slot":0,"lots":{"food_carrot":[1,0,0,0,0]}},{"slot":6,"lots":{"food_corn":[0,1,0]}}])
	var migrated: Dictionary = Checkpoint.restore(migrated_old)
	check(not migrated.is_empty(),"schema 13 mid-day migration")
	if migrated.is_empty():
		quit(1)
		return
	check(migrated["survival"].status_view()["pack"]["freshness"]["food_carrot"] == lots("food_carrot",2,1) and migrated["maintenance"].stock_view(1)["freshness"]["food_corn"] == lots("food_corn",14,1),"same previous midnight deadlines")
	check(advance(migrated) and not migrated["survival"].status_view()["pack"]["counts"].has("food_carrot") and migrated["maintenance"].stock_view(1)["freshness"]["food_corn"] == lots("food_corn",12,1),"legacy expiry after real midnight")
	var old_bytes: PackedByteArray = OldCodec.encode(migrated_old,2)
	check(not old_bytes.is_empty() and Codec.decode(old_bytes,2).get("state") == migrated_old,"legacy bytes unchanged")
	var historical: Dictionary = initial.duplicate(true)
	var plots: Array = historical["agriculture_state"]["agriculture"]["plots"]
	for i in range(3):
		plots[i]["growth"] = [3,4,5][i]
		plots[i]["planted_day"] = 0
	var ripe: Dictionary = Checkpoint.restore(historical)
	check(not ripe.is_empty(),"mature fixture")
	if ripe.is_empty():
		quit(1)
		return
	var survival: RefCounted = ripe["survival"]
	var actors: RefCounted = ripe["registry"]
	var upkeep: RefCounted = ripe["maintenance"]
	check(survival.harvest_crop(1,A) and survival.harvest_crop(1,B) and walk_to(actors,Vector2i(400,80)) and survival.harvest_crop(1,C),"harvest actual food")
	check(survival.transfer_base_stock(1,"food_corn",1,false) and survival.transfer_base_stock(1,"food_carrot",1,false),"withdraw food")
	check(walk_to(actors,Vector2i(32,80)) and walk_to(actors,Policy.VARIETY_SOURCE_PIXEL) and survival.deposit(5,"food_carrot",1),"source food")
	check(walk_to(actors,Vector2i(64,32)) and survival.take(2,"wood",3) and survival.take(2,"cloth",1) and survival.take(2,"scrap",2),"collect materials 2")
	check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"scrap",4) and survival.take(3,"stone",2) and walk_to(actors,TARGET),"collect materials 3")
	check(survival.transfer_base_stock(1,"wood",3,true) and survival.transfer_base_stock(1,"cloth",1,true) and survival.transfer_base_stock(1,"stone",2,true) and survival.transfer_base_stock(1,"scrap",6,true),"pay materials")
	for device in [Power.Device.SOLAR,Power.Device.BATTERY,Power.Device.LAMP,Power.Device.FRIDGE]:
		check(survival.install_base_power(1,device),"install device %d" % device)
	check(survival.set_base_lamp(1,true) and survival.set_base_fridge(1,true),"request electricity")
	check(not survival.install_base_power(1,Power.Device.FRIDGE) and not survival.set_base_fridge(1,true),"duplicate commands refused")
	var state: Dictionary = capture(ripe)
	check(not state.is_empty(),"paid state capture")
	if state.is_empty():
		quit(1)
		return
	var split: Dictionary = Checkpoint.split(state)
	check(split["lots"].size() == 5 and split["fridges"] == [{"id":1,"flags":5}] and Checkpoint.combine(split["legacy"],split["lots"],split["fridges"]) == state,"sparse pending overlay exact")
	check(Previous.restore({"schema":13,"agriculture_state":state["agriculture_state"]}).is_empty(),"old writer refuses v5")
	var pending = Checkpoint.restore(state)
	check(not pending.is_empty() and advance(pending),"settle unpowered previous interval")
	var grid: Dictionary = pending["power"].grid_view(1)
	check(grid["active"] == 15 and grid["cold_enabled"] and not grid["cold_served"] and grid["charge"] == 0,"no retroactive energy")
	check(pending["maintenance"].stock_view(1)["freshness"]["food_fresh"] == lots("food_fresh",46,3),"pending installation warms food")
	var dated: Dictionary = state.duplicate(true)
	var inv: Dictionary = Previous._inventories(dated["agriculture_state"])
	inv[0]["freshness"]["food_corn"] = lots("food_corn",2,1)
	inv[5]["freshness"]["food_carrot"] = lots("food_carrot",2,1)
	inv[6]["freshness"]["food_fresh"] = lots("food_fresh",4,3)
	inv[6]["resident"]["food_fresh"] = lots("food_fresh",4,2)
	var row: Dictionary = Checkpoint._power(dated["agriculture_state"])["grids"][0]
	row["active"] = 15
	row["enabled"] = true
	row["cold_enabled"] = true
	row["charge"] = 6
	var powered: Dictionary = Checkpoint.restore(dated)
	check(not powered.is_empty() and advance(powered),"actual powered settlement")
	if powered.is_empty():
		quit(1)
		return
	grid = powered["power"].grid_view(1)
	check(grid["cold_served"] and not grid["served"] and grid["charge"] == 3,"refrigerator priority over lamp, exact charge")
	var fresh: Array = lots("food_fresh",3,2)
	fresh[1] = 1
	check(powered["maintenance"].stock_view(1)["freshness"]["food_fresh"] == fresh,"resident portions cool, last arrival warm")
	check(not powered["survival"].status_view()["pack"]["counts"].has("food_corn") and not powered["survival"].snapshot()["supplies"]["containers"][4]["inventory"]["counts"].has("food_carrot"),"pack and source expire on same boundary")
	check(not powered["power"].process_slot(),"no duplicate settlement")
	var after: Dictionary = capture(powered)
	check(not after.is_empty(),"powered state persisted")
	var outage: Dictionary = dated.duplicate(true)
	Checkpoint._power(outage["agriculture_state"])["grids"][0]["charge"] = 2
	var dark: Dictionary = Checkpoint.restore(outage)
	check(not dark.is_empty() and advance(dark),"outage settlement")
	check(not dark["power"].grid_view(1)["cold_served"] and dark["power"].grid_view(1)["charge"] == 2 and dark["maintenance"].stock_view(1)["freshness"]["food_fresh"] == lots("food_fresh",2,3),"insufficient electricity no cooling or partial debit")
	var extra: Array = split["fridges"].duplicate(true)
	extra.append({"id":2,"flags":1})
	var fridge_only: Dictionary = Checkpoint.combine(split["legacy"],split["lots"],extra)
	check(not fridge_only.is_empty() and Checkpoint.split(fridge_only)["fridges"] == extra,"fridge-only grid roundtrip")
	var duplicates: Array = split["lots"].duplicate(true)
	duplicates.insert(0,duplicates[0])
	check(Checkpoint.combine(split["legacy"],duplicates,split["fridges"]).is_empty(),"duplicate lot rejected")
	check(Checkpoint.combine(split["legacy"],split["lots"],[{"id":1,"flags":9}]).is_empty(),"enabled inactive appliance rejected")
	var bytes: PackedByteArray = Codec.encode(after,7)
	check(not bytes.is_empty() and Codec.encode(after,7) == bytes and Codec.decode(bytes,7).get("state") == after,"canonical schema 14")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and OldCodec.decode(bytes,7)["status"] != "ok","generation and downgrade guard")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(7):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,Checkpoint.MAX_LOTS+1)
			1: body.encode_s32(offset,999)
			2: body.encode_s32(offset+4,999)
			3: body.encode_s32(offset+8,0)
			4: body.encode_s32(offset+16,21)
			5: body.encode_s32(16,2147483647)
			6: body.encode_s32(offset+bytes.decode_s32(20)*Codec.LOT_SIZE+4,32)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == "corrupt","forged sparse record %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-thermal-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,OldCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(legacy).get("generation") == 1 and new_store.load_latest().get("state") == legacy,"older generation readable")
	check(new_store.save(after).get("generation") == 2 and new_store.load_latest().get("state") == after,"append new generation")
	check(old_store.load_latest()["status"] in ["incompatible","limit"] and old_store.save(legacy)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and new_store.load_latest().get("state") == legacy and new_store.load_latest().get("recovered",false),"corrupt generation recovers legacy")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_THERMAL_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_THERMAL_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
