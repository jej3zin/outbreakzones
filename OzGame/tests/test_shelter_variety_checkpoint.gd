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
const Catalog = preload("res://survival/item_catalog.gd")
const Checkpoint = preload("res://shelter/variety_checkpoint.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")
const PreviousCheckpoint = preload("res://shelter/agriculture_checkpoint.gd")
const Codec = preload("res://shelter/variety_codec.gd")
const SeedCodec = preload("res://shelter/seed_codec.gd")
const PreviousCodec = preload("res://shelter/agriculture_codec.gd")
const PowerCodec = preload("res://shelter/power_codec.gd")
const ReinforcementCodec = preload("res://shelter/reinforcement_codec.gd")
const MaintenanceCodec = preload("res://shelter/maintenance_codec.gd")
const BaseCodec = preload("res://shelter/base_codec.gd")
const PlayCodec = preload("res://shelter/play_codec.gd")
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
	var survival: RefCounted = Policy.build(clock,actors,Policy.VARIETY_VERSION)
	check(survival != null and survival.uses_crop_varieties(),"v3 topology")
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

func _initialize() -> void:
	var safe: bool = true
	for y in range(Placement.MIN_CELL,Placement.MAX_CELL+1):
		for x in range(Placement.MIN_CELL,Placement.MAX_CELL+1):
			var cell := Vector3i(x,y,0)
			if Placement.allowed_cell(cell) and Placement.footprint(cell).grow(Placement.CLEARANCE).has_point(Vector2(Policy.VARIETY_SOURCE_PIXEL)):
				safe = false
	check(safe,"new source cannot block legal legacy construction")
	var world: Dictionary = fixture(12)
	var state: Dictionary = capture(world)
	check(not state.is_empty() and state.get("schema") == 12,"capture v12")
	if state.is_empty():
		quit(1)
		return
	var split: Dictionary = Checkpoint.split(state)
	check(not split.is_empty() and split["amounts"] == [1,0,0,1,0,0,0,0,1,0] and split["source"] == {"food":1} and split["base_seeds"] == [{"id":2,"carrot":0,"corn":1}],"all types and inventory locations")
	check(split["plots"].size() == 3 and split["legacy"]["agriculture_state"]["agriculture"]["plots"].is_empty(),"explicit plots extension")
	check(Checkpoint.combine(split["legacy"],split["amounts"],split["source"],split["base_seeds"],split["plots"]) == state,"exact extension reconstruction")
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty() and capture(restored) == state,"exact restored domain")
	check(SeedCheckpoint.restore({"schema":11,"agriculture_state":state["agriculture_state"]}).is_empty() and SeedCodec.encode({"schema":11,"agriculture_state":state["agriculture_state"]},1).is_empty(),"no downgrade")
	var full_pack: Dictionary = split["legacy"].duplicate(true)
	var legacy_pack: Dictionary = SeedCheckpoint._play_section(full_pack["agriculture_state"])["survival"]["supplies"]["pack"]
	legacy_pack["counts"] = {"water":20,"stone":2,"scrap":2}
	check(not SeedCheckpoint.restore(full_pack).is_empty() and Checkpoint.combine(full_pack,split["amounts"],split["source"],split["base_seeds"],split["plots"]).is_empty(),"combined extension capacity enforced")
	var duplicate_bases: Array = split["base_seeds"].duplicate(true)
	duplicate_bases.append(duplicate_bases[0])
	check(Checkpoint.combine(split["legacy"],split["amounts"],split["source"],duplicate_bases,split["plots"]).is_empty(),"duplicate variant stock rejected")
	var old: Dictionary = split["legacy"].duplicate(true)
	var generic: Dictionary = split["plots"][0].duplicate(true)
	generic.erase("seed_id")
	old["agriculture_state"]["agriculture"]["plots"] = [generic]
	var migrated: Dictionary = Checkpoint.restore(old)
	check(not migrated.is_empty(),"legacy 11 with actual crop")
	if not migrated.is_empty():
		var migrated_split: Dictionary = Checkpoint.split(capture(migrated))
		check(migrated_split["source"] == Policy.STARTER_VARIETIES and migrated_split["amounts"] == [0,0,0,0,0,0,0,0,0,0] and migrated_split["plots"] == [split["plots"][0]],"old crop intact; one new starter source")
		check(migrated_split["legacy"] == split["legacy"],"all non-crop legacy state unchanged")
	# Each species has distinct bounded maturity and returns only its own seeds.
	var historical: Dictionary = state.duplicate(true)
	var plots: Array = historical["agriculture_state"]["agriculture"]["plots"]
	for i in range(3):
		plots[i]["growth"] = [3,4,5][i]
		plots[i]["planted_day"] = 0
	var ripe: Dictionary = Checkpoint.restore(historical)
	check(not ripe.is_empty(),"mature generic, carrot and corn accepted")
	if not ripe.is_empty():
		check(ripe["survival"].harvest_crop(1,A) and ripe["survival"].harvest_crop(1,B),"harvest generic and carrot")
		check(walk_to(ripe["registry"],Vector2i(400,80)) and ripe["survival"].harvest_crop(1,C),"harvest corn")
		check(ripe["maintenance"].stock_view(1)["counts"] == {"food":13,"seed":2,"seed_carrot":2,"seed_corn":2} and not ripe["survival"].harvest_crop(1,C),"species-specific conservative yields")
	for item in ["food","seed_carrot"]:
		var full: Dictionary = historical.duplicate(true)
		var stocks: Array = SeedCheckpoint._maintenance_section(full["agriculture_state"])["maintenance"]["stocks"]
		stocks.push_front({"id":1,"inventory":{"schema":1,"mass_limit_g":75000,"volume_limit_ml":100000,"counts":{item:19 if item == "food" else 49}}})
		var candidate: Dictionary = Checkpoint.restore(full)
		check(not candidate.is_empty() and not candidate["survival"].harvest_crop(1,B) and capture(candidate) == full,"failed combined capacity preserves plot and stock: "+item)
	# Real clock boundary: prior planted day never matures; species-specific
	# limits are evaluated against the same deterministic weather.
	var growth_state: Dictionary = state.duplicate(true)
	for row in growth_state["agriculture_state"]["agriculture"]["plots"]:
		row["planted_day"] = 0
		row["moisture"] = 4
	var grown: Dictionary = Checkpoint.restore(growth_state)
	var temp: int = Climate.sample(12,43200,Terrain.SEED)["temperature_c"]
	check(not grown.is_empty() and advance(grown),"real midnight")
	if not grown.is_empty():
		for i in range(3):
			var spec: Dictionary = Crops.definition(Crops.SEED_IDS[i])
			check(grown["agriculture"].plot_view([A,B,C][i])["growth"] == (1 if temp >= spec["min_temp"] and temp <= spec["max_temp"] else 0),"temperature window "+Crops.SEED_IDS[i])
	# The same dry day harms thirsty corn sooner; damp soil is enough
	# for carrots and generic seeds. No rain on day 12 for this fixed seed.
	var drought_state: Dictionary = state.duplicate(true)
	for row in drought_state["agriculture_state"]["agriculture"]["plots"]:
		row["planted_day"] = 0
		row["moisture"] = 1
		row["dry_days"] = 1
	var drought: Dictionary = Checkpoint.restore(drought_state)
	check(not drought.is_empty() and advance(drought),"dry-day midnight")
	if not drought.is_empty():
		check(drought["agriculture"].plot_view(A)["growth"] == 1 and drought["agriculture"].plot_view(B)["growth"] == 1 and not drought["agriculture"].has_plot(C),"corn dies at second dry day; others grow")
	# Summer and winter use the same weather sampler, not hardcoded seasons.
	for day in [95,275]:
		var seasonal: Dictionary = fixture(day)
		var seasonal_state: Dictionary = capture(seasonal)
		if seasonal_state.is_empty():
			check(false,"season fixture")
			continue
		for row in seasonal_state["agriculture_state"]["agriculture"]["plots"]:
			row["planted_day"] = 0
			row["moisture"] = 4
		var growing: Dictionary = Checkpoint.restore(seasonal_state)
		check(not growing.is_empty() and advance(growing),"seasonal midnight")
		if not growing.is_empty():
			var expected: Array = [1,0,1] if day == 95 else [0,1,0]
			for i in range(3):
				check(growing["agriculture"].plot_view([A,B,C][i])["growth"] == expected[i],"warm/cold window %d %s" % [day,Crops.SEED_IDS[i]])
	var invalid: Dictionary = historical.duplicate(true)
	invalid["agriculture_state"]["agriculture"]["plots"][1]["growth"] = 5
	check(Checkpoint.restore(invalid).is_empty(),"carrot maturity bound")
	invalid = historical.duplicate(true)
	invalid["agriculture_state"]["agriculture"]["plots"][2]["dry_days"] = 2
	check(Checkpoint.restore(invalid).is_empty(),"corn drought bound")
	invalid = historical.duplicate(true)
	invalid["agriculture_state"]["agriculture"]["plots"][0]["seed_id"] = "food"
	check(Checkpoint.restore(invalid).is_empty(),"invalid species")
	var bytes: PackedByteArray = Codec.encode(historical,7)
	check(not bytes.is_empty() and Codec.encode(historical,7) == bytes and Codec.decode(bytes,7).get("state") == historical,"canonical binary including 4/5 day crops")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and SeedCodec.decode(bytes,7)["status"] != "ok","generation and downgrade guards")
	check(Codec.decode(SeedCodec.encode(old,2),2).get("state") == old,"schema 11 bytes compatible")
	var extension: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	var plot_offset: int = extension+Codec.FIXED_SIZE+bytes.decode_s32(20)*Codec.BASE_ROW_SIZE
	for mode in range(10):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(24,129)
			1: body.encode_s32(extension,-1)
			2: body.encode_s32(extension+4,51)
			3: body.encode_s32(extension+40+4*4,20)
			4: body.encode_s32(plot_offset+32,3)
			5: body.encode_s32(plot_offset+16,4)
			6: body.encode_s32(16,2147483647)
			7: body.encode_s32(12,2)
			8: body.encode_s32(20,-1)
			9: body.encode_s32(plot_offset+12,999)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == ("incompatible" if mode == 7 else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-variety-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,SeedCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(old).get("generation") == 1 and new_store.load_latest().get("state") == old,"old generation readable")
	check(new_store.save(historical).get("generation") == 2 and new_store.load_latest().get("state") == historical,"append new generation")
	check(old_store.load_latest()["status"] in ["incompatible","limit"] and old_store.save(old)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and new_store.load_latest().get("state") == old and new_store.load_latest().get("recovered",false),"corrupt newest recovers old record")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_VARIETY_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_VARIETY_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
