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
const Checkpoint = preload("res://shelter/treatment_checkpoint.gd")
const Previous = preload("res://shelter/water_checkpoint.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Codec = preload("res://shelter/treatment_codec.gd")
const OldCodec = preload("res://shelter/water_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Power = preload("res://shelter/base_power.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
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
	var survival: RefCounted = Policy.build(clock,actors,Policy.TREATMENT_VERSION)
	check(survival != null and survival.uses_treatment_profile(),"v7 topology")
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

func install(world: Dictionary) -> bool:
	var survival: RefCounted = world["survival"]
	var actors: RefCounted = world["registry"]
	var farm: RefCounted = world["agriculture"]
	var upkeep: RefCounted = world["maintenance"]
	check(not survival.install_water_treatment(1) and not survival.operate_water_treatment(1),"no station or collector")
	check(walk_to(actors,Vector2i(64,32)) and survival.take(2,"wood",4) and survival.take(2,"cloth",1),"source wood and cloth")
	check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"stone",2),"source stone")
	check(not survival.install_water_treatment(1),"remote station denied")
	check(walk_to(actors,TARGET) and survival.transfer_base_stock(1,"wood",4,true) and survival.transfer_base_stock(1,"cloth",1,true) and survival.transfer_base_stock(1,"stone",2,true),"transfer infrastructure and fuel")
	var before: Dictionary = upkeep.snapshot()
	check(not survival.install_water_treatment(1) and upkeep.snapshot() == before,"collector prerequisite before debit")
	check(survival.install_rain_collector(1) and survival.install_water_treatment(1) and not survival.install_water_treatment(1),"paid collector and station once")
	check(upkeep.stock_view(1)["counts"] == {"wood":1} and farm.treatment_status(1) == "livre" and farm.treatment_view(2).is_empty(),"exact debit, no pending credit")
	var state: Dictionary = capture(world)
	check(not survival.operate_water_treatment(1) and capture(world) == state,"no raw water, fuel conserved")
	check(walk_to(actors,Vector2i(464,80)) and not survival.install_water_treatment(2) and not survival.operate_water_treatment(1) and walk_to(actors,TARGET),"base scope")
	return farm.treatment_status(1) == "livre"

func tick(world: Dictionary) -> int:
	return world["clock"].day_index()*Clock.TICKS_PER_DAY+world["clock"].tick_of_day()

func _initialize() -> void:
	var world: Dictionary = fixture(15)
	var initial: Dictionary = capture(world)
	check(initial.get("schema") == 16 and initial["agriculture_state"]["agriculture"]["treatments"].is_empty(),"new topology, no invented infrastructure")
	if initial.is_empty():
		quit(1)
		return
	check(install(world),"paid infrastructure")
	var paid: Dictionary = capture(world)
	check(not paid.is_empty(),"paid snapshot")
	if paid.is_empty():
		quit(1)
		return
	var historical: Dictionary = paid.duplicate(true)
	historical["agriculture_state"]["agriculture"]["collectors"][0]["installed_day"] = 11
	var wet: Dictionary = Checkpoint.restore(historical)
	check(not wet.is_empty() and advance(wet),"actual complete wet day")
	if wet.is_empty():
		quit(1)
		return
	var farm: RefCounted = wet["agriculture"]
	var survival: RefCounted = wet["survival"]
	var upkeep: RefCounted = wet["maintenance"]
	check(farm.collector_view(1)["reserve"] == 4 and farm.treatment_status(1) == "livre","four non-potable units")
	var with_raw: Dictionary = capture(wet)
	var legacy: Dictionary = Checkpoint.split(with_raw)["legacy"]
	var migrated: Dictionary = Checkpoint.restore(legacy)
	check(not migrated.is_empty() and migrated["agriculture"].collector_view(1) == farm.collector_view(1) and migrated["agriculture"].treatment_view(1).is_empty() and migrated["maintenance"].stock_view(1) == upkeep.stock_view(1),"schema 15 migration retains reservoir and stock, no free station")
	check(Codec.decode(OldCodec.encode(legacy,2),2).get("state") == legacy,"previous bytes readable")
	var raw_short: Dictionary = with_raw.duplicate(true)
	raw_short["agriculture_state"]["agriculture"]["collectors"][0]["reserve"] = 1
	var shortage: Dictionary = Checkpoint.restore(raw_short)
	check(not shortage.is_empty() and not shortage["survival"].operate_water_treatment(1) and capture(shortage) == raw_short,"insufficient raw water atomic")
	check(survival.transfer_base_stock(1,"wood",1,false),"remove fuel")
	var no_fuel: Dictionary = capture(wet)
	check(not survival.operate_water_treatment(1) and capture(wet) == no_fuel,"insufficient fuel atomic")
	check(survival.transfer_base_stock(1,"wood",1,true),"return fuel")
	wet["clock"].set_paused(true)
	check(not survival.operate_water_treatment(1),"paused command denied")
	wet["clock"].set_paused(false)
	var start: int = tick(wet)
	check(survival.operate_water_treatment(1),"start actual paid cycle")
	check(farm.collector_view(1)["reserve"] == 2 and upkeep.stock_view(1)["counts"].is_empty() and farm.treatment_view(1)["ready_tick"] == start+Farm.TREATMENT_TICKS and farm.treatment_status(1) == "tratando","two raw and one fuel debited, no output")
	var pending: Dictionary = capture(wet)
	check(not pending.is_empty() and not survival.operate_water_treatment(1) and capture(wet) == pending,"cannot collect or repeat early")
	check(not survival.consume("water") and not survival.transfer_base_stock(1,"water",1,false),"pending not drinkable or transferable")
	var split: Dictionary = Checkpoint.split(pending)
	check(split["treatments"].size() == 1 and Checkpoint.combine(split["legacy"],split["treatments"]) == pending,"pending exact extension")
	check(Previous.restore({"schema":15,"agriculture_state":pending["agriculture_state"]}).is_empty(),"old checkpoint cannot downgrade")
	var bytes: PackedByteArray = Codec.encode(pending,7)
	check(not bytes.is_empty() and Codec.encode(pending,7) == bytes and Codec.decode(bytes,7).get("state") == pending,"canonical pending bytes")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and OldCodec.decode(bytes,7)["status"] != "ok","generation and downgrade guard")
	var replay: Dictionary = Checkpoint.restore(Codec.decode(bytes,7)["state"])
	check(not replay.is_empty() and capture(replay) == pending,"exact F5/F9 runtime resume")
	if replay.is_empty():
		quit(1)
		return
	farm = replay["agriculture"]
	survival = replay["survival"]
	upkeep = replay["maintenance"]
	replay["clock"].set_paused(true)
	check(not advance(replay) and tick(replay) == start and farm.treatment_status(1) == "tratando","paused time not counted")
	replay["clock"].set_paused(false)
	var passed: bool = true
	for i in range(Farm.TREATMENT_TICKS-1):
		if not advance(replay):
			passed = false
			break
	check(passed and tick(replay) == start+Farm.TREATMENT_TICKS-1 and farm.treatment_status(1) == "tratando","17999 real game ticks, one short")
	check(not survival.operate_water_treatment(1) and upkeep.stock_view(1)["counts"].is_empty(),"exact deadline not yet reached")
	check(advance(replay) and tick(replay) == start+Farm.TREATMENT_TICKS and farm.treatment_status(1) == "pronto","18000th real tick makes batch ready")
	var ready: Dictionary = capture(replay)
	check(not ready.is_empty() and upkeep.stock_view(1)["counts"].is_empty(),"finished batch retained until collected")
	if ready.is_empty():
		quit(1)
		return
	var capped: Dictionary = ready.duplicate(true)
	var stocks: Array = SeedCheckpoint._maintenance_section(capped["agriculture_state"])["maintenance"]["stocks"]
	stocks.push_front({"id":1,"inventory":{"schema":3,"mass_limit_g":75000,"volume_limit_ml":100000,"counts":{"water":20},"freshness":{},"resident":{}}})
	var full: Dictionary = Checkpoint.restore(capped)
	check(not full.is_empty() and not full["survival"].operate_water_treatment(1) and capture(full) == capped,"full potable stock retains paid batch")
	check(full["survival"].transfer_base_stock(1,"water",1,false) and full["survival"].operate_water_treatment(1) and full["maintenance"].stock_view(1)["counts"]["water"] == 20 and full["agriculture"].treatment_status(1) == "livre","free one capacity then collect exactly once")
	var abandoned: Dictionary = Checkpoint.restore(ready)
	check(not abandoned.is_empty() and abandoned["bases"].abandon(1) and not abandoned["survival"].operate_water_treatment(1) and abandoned["agriculture"].treatment_status(1) == "pronto","abandoned pending batch is preserved")
	check(abandoned["bases"].occupy(1) and abandoned["survival"].operate_water_treatment(1),"reclaim then collect")
	check(walk_to(replay["registry"],Vector2i(464,80)) and not survival.operate_water_treatment(1) and walk_to(replay["registry"],TARGET),"remote pickup denied")
	check(survival.operate_water_treatment(1) and farm.treatment_status(1) == "livre" and upkeep.stock_view(1)["counts"] == {"water":1} and farm.collector_view(1)["reserve"] == 2,"collect exact potable credit")
	check(not survival.operate_water_treatment(1) and upkeep.stock_view(1)["counts"] == {"water":1},"no repeat without fuel")
	var thirst: int = survival.status_view()["needs"]["thirst"]
	check(survival.transfer_base_stock(1,"water",1,false) and survival.consume("water") and survival.status_view()["needs"]["thirst"] < thirst and upkeep.stock_view(1)["counts"].is_empty(),"legitimate treated water can be withdrawn and drunk")
	var after: Dictionary = capture(replay)
	check(Codec.decode(Codec.encode(after,8),8).get("state") == after,"post-consumption save exact")
	var duplicates: Array = split["treatments"].duplicate(true)
	duplicates.append(duplicates[0].duplicate(true))
	check(Checkpoint.combine(split["legacy"],duplicates).is_empty(),"duplicate station rejected")
	for mode in range(7):
		var invalid: Dictionary = ready["agriculture_state"]["agriculture"].duplicate(true)
		var row: Dictionary = invalid["treatments"][0]
		match mode:
			0: row["id"] = 2
			1: row["installed_tick"] = -1
			2: row["installed_tick"] = tick(replay)+1
			3: row["ready_tick"] = row["installed_tick"]+1
			4: row["ready_tick"] = Farm.MAX_TICK+1
			5: row["ready_tick"] = tick(replay)+Farm.TREATMENT_TICKS+1
			6: row["ready_tick"] = true
		var before: Dictionary = farm.snapshot()
		check(not farm.restore(invalid) and farm.snapshot() == before,"invalid station atomic %d" % mode)
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(6):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,Bases.MAX_BASES+1)
			1: body.encode_s32(offset,999)
			2: body.encode_s64(offset+4,-1)
			3: body.encode_s64(offset+12,-2)
			4: body.encode_s32(16,2147483647)
			5: body.encode_s64(offset+12,Farm.MAX_TICK+1)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == "corrupt","forged record %d" % mode)
	var far: Dictionary = fixture(20000)
	check(install(far),"long-calendar paid fixture")
	var far_state: Dictionary = capture(far)
	far_state["agriculture_state"]["agriculture"]["collectors"][0]["installed_day"] = 19996
	far_state["agriculture_state"]["agriculture"]["collectors"][0]["reserve"] = 2
	var long_clock: Dictionary = Checkpoint.restore(far_state)
	check(not long_clock.is_empty() and long_clock["survival"].operate_water_treatment(1),"long-calendar paid cycle")
	var long_state: Dictionary = capture(long_clock)
	check(long_clock["agriculture"].treatment_view(1)["ready_tick"] > 2147483647 and Codec.decode(Codec.encode(long_state,9),9).get("state") == long_state,"64-bit tick persistence")
	var directory := ProjectSettings.globalize_path("user://oz-treatment-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,OldCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(legacy).get("generation") == 1 and new_store.load_latest().get("state") == legacy,"read prior generation")
	check(new_store.save(pending).get("generation") == 2 and new_store.load_latest().get("state") == pending,"append pending generation")
	check(old_store.load_latest()["status"] in ["incompatible","limit"] and old_store.save(legacy)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and new_store.load_latest().get("state") == legacy and new_store.load_latest().get("recovered",false),"recover earlier generation")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_TREATMENT_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_TREATMENT_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
