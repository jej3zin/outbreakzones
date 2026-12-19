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
const Checkpoint = preload("res://shelter/food_checkpoint.gd")
const Previous = preload("res://shelter/variety_checkpoint.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Codec = preload("res://shelter/food_codec.gd")
const OldCodec = preload("res://shelter/variety_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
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
	var survival: RefCounted = Policy.build(clock,actors,Policy.FOOD_VERSION)
	check(survival != null and survival.uses_food_profile(),"v4 topology")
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

func inventory_checks() -> void:
	var a = Inventory.new()
	var b = Inventory.new()
	var legacy = Inventory.new()
	var tight = Inventory.new()
	check(a.configure(12000,16000,true) and b.configure(12000,16000,true) and legacy.configure(12000,16000) and tight.configure(100,100,true),"fresh inventory profiles")
	check(not legacy.apply({"food_carrot":1}) and legacy.snapshot().get("schema") == 1,"legacy rejects perishable goods")
	check(a.apply({"food_carrot":3,"food_corn":2,"food":1}) and a.snapshot()["freshness"] == {"food_carrot":[0,0,0,0,3],"food_corn":[0,0,2]},"fresh credit creates correct batches")
	a._settle_food_day()
	check(a.apply({"food_carrot":2}) and a.snapshot()["freshness"]["food_carrot"] == [0,0,0,3,2],"older lot and newer lot stay distinct")
	check(a.transfer_to(b,"food_carrot",4) and b.snapshot()["freshness"]["food_carrot"] == [0,0,0,3,1] and a.snapshot()["freshness"]["food_carrot"] == [0,0,0,0,1],"oldest-first mixed transfer exact")
	var before: Dictionary = b.snapshot()
	check(not b.transfer_to(tight,"food_carrot",1) and not b.transfer_to(legacy,"food_carrot",1) and b.snapshot() == before and tight.snapshot()["counts"].is_empty(),"capacity/profile rejection atomic")
	check(b.transfer_to(a,"food_carrot",2) and a.snapshot()["freshness"]["food_carrot"] == [0,0,0,2,1],"roundtrip does not refresh")
	check(a.apply({"food_carrot":-1}) and a.snapshot()["freshness"]["food_carrot"] == [0,0,0,1,1],"consumption oldest first")
	check(a.apply({"food_carrot":-2,"food_dried":1}) and a.snapshot()["freshness"]["food_dried"][19] == 1 and not a.snapshot()["counts"].has("food_carrot"),"transformation consumes both lots")
	for i in range(2):
		a._settle_food_day()
	check(not a.snapshot()["counts"].has("food_corn") and a.quantity("food") == 1 and a.snapshot()["freshness"]["food_dried"][17] == 1,"expiry without deleting generic food")
	var saved: Dictionary = b.snapshot()
	for mode in range(5):
		var invalid: Dictionary = saved.duplicate(true)
		match mode:
			0: invalid["freshness"]["food_carrot"][0] = -1
			1: invalid["freshness"]["food_carrot"][0] = 1
			2: invalid["freshness"]["food_carrot"].append(0)
			3: invalid["freshness"].erase("food_carrot")
			4: invalid["freshness"]["food"] = [1]
		check(not b.restore(invalid) and b.snapshot() == saved,"invalid lot restore %d" % mode)
	check(b.restore(saved) and b.snapshot() == saved,"exact individual inventory")

func _initialize() -> void:
	inventory_checks()
	var world: Dictionary = fixture(12)
	var initial: Dictionary = capture(world)
	check(initial.get("schema") == 13,"schema 13 capture")
	if initial.is_empty():
		quit(1)
		return
	var initial_split: Dictionary = Checkpoint.split(initial)
	check(initial_split["rows"].is_empty(),"no invented fresh food")
	var legacy: Dictionary = initial_split["legacy"]
	var migration: Dictionary = Checkpoint.restore(legacy)
	check(not migration.is_empty() and capture(migration) == initial,"unchanged old crop, generic food, seeds and clock")
	check(OldCodec.decode(OldCodec.encode(legacy,2),2).get("state") == legacy and Codec.decode(OldCodec.encode(legacy,2),2).get("state") == legacy,"schema 12 bytes unchanged")
	var historical: Dictionary = initial.duplicate(true)
	var plots: Array = historical["agriculture_state"]["agriculture"]["plots"]
	for i in range(3):
		plots[i]["growth"] = [3,4,5][i]
		plots[i]["planted_day"] = 0
	var ripe: Dictionary = Checkpoint.restore(historical)
	check(not ripe.is_empty(),"mature state")
	if ripe.is_empty():
		quit(1)
		return
	var survival: RefCounted = ripe["survival"]
	var actors: RefCounted = ripe["registry"]
	var farm: RefCounted = ripe["agriculture"]
	var upkeep: RefCounted = ripe["maintenance"]
	check(survival.harvest_crop(1,A) and survival.harvest_crop(1,B) and walk_to(actors,Vector2i(400,80)) and survival.harvest_crop(1,C),"harvest three unique foods")
	check(upkeep.stock_view(1)["counts"] == {"food_fresh":3,"food_carrot":4,"food_corn":6,"seed":2,"seed_carrot":2,"seed_corn":2} and farm.snapshot()["plots"].is_empty(),"native produce and own seeds, no generic food credit")
	check(upkeep.stock_view(1)["freshness"] == {"food_fresh":[0,0,0,3],"food_carrot":[0,0,0,0,4],"food_corn":[0,0,6]},"all harvested lots fresh")
	var before: Dictionary = upkeep.snapshot()
	check(not survival.preserve_food(1,"food_carrot") and upkeep.snapshot() == before,"preservation needs fuel")
	check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"wood",2) and walk_to(actors,TARGET) and survival.transfer_base_stock(1,"wood",2,true),"fuel obtained normally")
	check(survival.preserve_food(1,"food_carrot") and upkeep.stock_view(1)["counts"]["food_carrot"] == 2 and upkeep.stock_view(1)["counts"]["wood"] == 1 and upkeep.stock_view(1)["counts"]["food_dried"] == 1 and upkeep.stock_view(1)["freshness"]["food_dried"][19] == 1,"preserved portion with exact cost and longer life")
	check(not survival.preserve_food(1,"food_dried") and not survival.preserve_food(2,"food_corn"),"no redrying or remote preservation")
	for item in ["food_fresh","food_carrot","food_corn","food_dried"]:
		check(survival.transfer_base_stock(1,item,1,false),"withdraw "+item)
	check(survival.transfer_base_stock(1,"food_corn",1,false),"second corn")
	check(walk_to(actors,Vector2i(464,80)) and survival.transfer_base_stock(2,"seed_corn",1,false) and survival.transfer_base_stock(2,"food_carrot",1,true),"food-only base stock")
	check(walk_to(actors,Vector2i(32,80)) and walk_to(actors,Policy.VARIETY_SOURCE_PIXEL) and survival.deposit(5,"food_corn",1) and walk_to(actors,Vector2i(32,80)) and walk_to(actors,TARGET),"container transfer")
	var state: Dictionary = capture(ripe)
	check(not state.is_empty(),"capture after paid transfers")
	if state.is_empty():
		quit(1)
		return
	var split: Dictionary = Checkpoint.split(state)
	check(split["rows"].size() == 4 and split["rows"][0]["slot"] == 0 and split["rows"][1]["slot"] == 5 and split["rows"][2]["slot"] == 6 and split["rows"][3]["slot"] == 7,"pack, source, mixed and food-only base encoded")
	check(Checkpoint.combine(split["legacy"],split["rows"]) == state,"exact lot overlay")
	var full_legacy: Dictionary = split["legacy"].duplicate(true)
	SeedCheckpoint._play_section(full_legacy["agriculture_state"])["survival"]["supplies"]["pack"]["counts"] = {"water":20,"stone":2,"scrap":2}
	check(not Previous.restore(full_legacy).is_empty() and Checkpoint.combine(full_legacy,split["rows"]).is_empty(),"combined legacy plus lots enforce pack mass")
	var duplicate: Array = split["rows"].duplicate(true)
	duplicate.insert(0,duplicate[0])
	check(Checkpoint.combine(split["legacy"],duplicate).is_empty(),"duplicate lot scope refused")
	check(Previous.restore({"schema":12,"agriculture_state":state["agriculture_state"]}).is_empty() and OldCodec.encode({"schema":12,"agriculture_state":state["agriculture_state"]},1).is_empty(),"old writer cannot downgrade")
	# Historical batches with different remaining lives. Settle one real
	# midnight, including stock of an abandoned base and unopened container.
	var dated: Dictionary = state.duplicate(true)
	var inventories: Dictionary = Checkpoint._inventories(dated["agriculture_state"])
	inventories[0]["freshness"]["food_fresh"] = [1,0,0,0]
	inventories[5]["freshness"]["food_corn"] = [1,0,0]
	inventories[6]["freshness"]["food_corn"] = [1,1,2]
	inventories[7]["freshness"]["food_carrot"] = [1,0,0,0,0]
	var aged: Dictionary = Checkpoint.restore(dated)
	check(not aged.is_empty(),"mixed-aged lots restore")
	if aged.is_empty():
		quit(1)
		return
	check(walk_to(aged["registry"],Vector2i(464,80)) and aged["bases"].abandon(2) and walk_to(aged["registry"],TARGET),"abandon food-only base")
	check(advance(aged),"actual midnight exactly once")
	check(not aged["survival"].status_view()["pack"]["counts"].has("food_fresh") and aged["survival"].status_view()["pack"]["freshness"]["food_dried"][18] == 1,"pack expires and preserved portion ages")
	check(not aged["survival"].snapshot()["supplies"]["containers"][4]["inventory"]["counts"].has("food_corn"),"unopened cache spoils")
	check(aged["maintenance"].stock_view(1)["freshness"]["food_corn"] == [1,2,0] and aged["maintenance"].stock_view(2)["counts"].is_empty(),"mixed and abandoned stocks age; empty stock removed")
	check(aged["survival"].eat_next_food() and not aged["survival"].status_view()["pack"]["counts"].has("food_corn") and aged["survival"].status_view()["pack"]["counts"]["food_dried"] == 1 and aged["survival"].status_view()["pack"]["counts"]["food"] == 1,"eat soonest-to-expire before durable legacy")
	check(not aged["survival"].eat_next_food(),"satisfied hunger prevents waste")
	var after: Dictionary = capture(aged)
	check(not after.is_empty() and Codec.decode(Codec.encode(after,8),8).get("state") == after,"post-midnight exact persistence")
	# Production and preservation must leave both source and output unchanged
	# if an item cap rejects the multi-item transaction.
	var full: Dictionary = state.duplicate(true)
	var base: Dictionary = Checkpoint._inventories(full["agriculture_state"])[6]
	base["counts"]["food_dried"] = 20
	base["freshness"]["food_dried"] = Foods.empty_lots("food_dried")
	base["freshness"]["food_dried"][19] = 20
	var capped: Dictionary = Checkpoint.restore(full)
	check(not capped.is_empty() and not capped["survival"].preserve_food(1,"food_fresh") and capture(capped) == full,"full output preserves fresh food and fuel")
	var capped_harvest: Dictionary = historical.duplicate(true)
	var stocks: Array = SeedCheckpoint._maintenance_section(capped_harvest["agriculture_state"])["maintenance"]["stocks"]
	stocks.push_front({"id":1,"inventory":{"schema":2,"mass_limit_g":75000,"volume_limit_ml":100000,"counts":{"food_carrot":19},"freshness":{"food_carrot":[0,0,0,0,19]}}})
	var unharvested: Dictionary = Checkpoint.restore(capped_harvest)
	check(not unharvested.is_empty() and not unharvested["survival"].harvest_crop(1,B) and capture(unharvested) == capped_harvest,"capacity blocks both harvest credits, retains plot")
	var bytes: PackedByteArray = Codec.encode(dated,7)
	check(not bytes.is_empty() and Codec.encode(dated,7) == bytes and Codec.decode(bytes,7).get("state") == dated,"canonical schema 13 including mixed lots")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and OldCodec.decode(bytes,7)["status"] != "ok","generation and downgrade protection")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(8):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,Codec.MAX_ROWS+1)
			1: body.encode_s32(offset,999)
			2: body.encode_s32(offset+4,-1)
			3: body.encode_s32(offset+4,21)
			4: body.encode_s32(offset+Codec.ROW_SIZE,0)
			5: body.encode_s32(16,2147483647)
			6: body.encode_s32(12,3)
			7: 
				for i in range(Foods.BUCKET_COUNT):
					body.encode_s32(offset+4+i*4,0)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == ("incompatible" if mode == 6 else "corrupt"),"forged lot record %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-food-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,OldCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(legacy).get("generation") == 1 and new_store.load_latest().get("state") == legacy,"older generation readable")
	check(new_store.save(dated).get("generation") == 2 and new_store.load_latest().get("state") == dated,"append new exact generation")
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
	print("OZ_SHELTER_FOOD_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_FOOD_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
