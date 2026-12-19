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
const Checkpoint = preload("res://shelter/water_checkpoint.gd")
const Previous = preload("res://shelter/thermal_checkpoint.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Codec = preload("res://shelter/water_codec.gd")
const OldCodec = preload("res://shelter/thermal_codec.gd")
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
	var survival: RefCounted = Policy.build(clock,actors,Policy.WATER_VERSION)
	check(survival != null and survival.uses_water_profile(),"v6 topology")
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
	var before: Dictionary = upkeep.snapshot()
	check(not survival.install_rain_collector(1) and not survival.set_auto_irrigation(1,true) and upkeep.snapshot() == before,"cannot install without materials")
	check(walk_to(actors,Vector2i(64,32)) and survival.take(2,"wood",2) and survival.take(2,"cloth",1),"source wood and cloth")
	check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"stone",1),"source stone")
	check(not survival.install_rain_collector(1),"outside base denied")
	check(walk_to(actors,TARGET) and survival.transfer_base_stock(1,"wood",2,true) and survival.transfer_base_stock(1,"cloth",1,true) and survival.transfer_base_stock(1,"stone",1,true),"transfer installation materials")
	check(survival.install_rain_collector(1) and not survival.install_rain_collector(1) and upkeep.stock_view(1)["counts"].is_empty(),"pay once atomically")
	check(farm.collector_view(1)["reserve"] == 0 and not farm.collector_view(1)["enabled"] and farm.collector_view(2).is_empty(),"no initial water or remote collector")
	check(not survival.set_auto_irrigation(1,1) and survival.set_auto_irrigation(1,true) and not survival.set_auto_irrigation(1,true),"typed toggle and duplicate denial")
	check(walk_to(actors,Vector2i(464,80)) and not survival.set_auto_irrigation(1,false) and not survival.install_rain_collector(2) and walk_to(actors,TARGET),"base scope and material conservation")
	return farm.collector_view(1)["requested"] and not farm.collector_view(1)["enabled"]

func _initialize() -> void:
	var world: Dictionary = fixture(15)
	var initial: Dictionary = capture(world)
	check(initial.get("schema") == 15 and initial["agriculture_state"]["agriculture"]["collectors"].is_empty(),"new topology has no invented collectors")
	if initial.is_empty():
		quit(1)
		return
	var first: Dictionary = Checkpoint.split(initial)
	var legacy: Dictionary = first["legacy"]
	var migrated: Dictionary = Checkpoint.restore(legacy)
	check(not migrated.is_empty() and capture(migrated) == initial,"schema 14 migration preserves all existing domains")
	check(Codec.decode(OldCodec.encode(legacy,2),2).get("state") == legacy,"schema 14 bytes remain readable")
	check(install(world),"paid pending collector")
	var pending: Dictionary = capture(world)
	check(not pending.is_empty(),"paid pending checkpoint")
	if pending.is_empty():
		quit(1)
		return
	var farm: RefCounted = world["agriculture"]
	check(Farm._rain_slots(15) == 4 and Farm._rain_slots(14) == 0,"deterministic wet and dry fixtures")
	check(advance(world) and farm.collector_view(1)["reserve"] == 0 and farm.collector_view(1)["enabled"],"installation day no retroactive rain; requested latches")
	check(not farm.process_day(),"day cannot be repeated")
	# Explicit historical paid collector, installed before the complete wet day.
	var wet: Dictionary = pending.duplicate(true)
	var row: Dictionary = wet["agriculture_state"]["agriculture"]["collectors"][0]
	row["installed_day"] = 11
	row["enabled"] = true
	var raining: Dictionary = Checkpoint.restore(wet)
	check(not raining.is_empty() and advance(raining),"settle actual wet midnight")
	if raining.is_empty():
		quit(1)
		return
	var collected: Dictionary = raining["agriculture"].collector_view(1)
	check(collected["reserve"] == 4 and collected["last_collected"] == 4 and collected["last_used"] == 0,"rain credits four non-potable units, no needless irrigation")
	check(raining["maintenance"].stock_view(1)["counts"].is_empty() and not raining["survival"].status_view()["pack"]["counts"].has("water"),"rain cannot produce potable inventory")
	var wet_after: Dictionary = capture(raining)
	check(not wet_after.is_empty() and not raining["survival"].consume("water") and capture(raining) == wet_after,"rainwater cannot be drunk")
	check(raining["survival"].water_crop(1,A) and raining["agriculture"].plot_view(A)["moisture"] == 4 and raining["agriculture"].collector_view(1)["reserve"] == 3,"manual K uses one reserve unit")
	check(not raining["survival"].water_crop(1,A) and raining["agriculture"].collector_view(1)["reserve"] == 3,"full plant no debit")
	var full: Dictionary = wet.duplicate(true)
	full["agriculture_state"]["agriculture"]["collectors"][0]["reserve"] = 11
	var capped: Dictionary = Checkpoint.restore(full)
	check(not capped.is_empty() and advance(capped) and capped["agriculture"].collector_view(1)["reserve"] == 12 and capped["agriculture"].collector_view(1)["last_collected"] == 1,"overflow never credited")
	var abandoned: Dictionary = Checkpoint.restore(wet)
	check(not abandoned.is_empty() and abandoned["bases"].abandon(1) and advance(abandoned) and abandoned["agriculture"].collector_view(1)["reserve"] == 4,"abandoned collector passively fills")
	check(not abandoned["survival"].water_crop(1,A) and not abandoned["survival"].set_auto_irrigation(1,false),"abandoned commands denied")
	# Dry day with three eligible historical plots and only one reserve unit.
	var dry_world: Dictionary = fixture(14)
	check(install(dry_world),"dry fixture paid")
	var dry: Dictionary = capture(dry_world)
	var plots: Array = dry["agriculture_state"]["agriculture"]["plots"]
	for plot in plots:
		plot["planted_day"] = 0
		plot["moisture"] = 0
	var historical: Dictionary = dry["agriculture_state"]["agriculture"]["collectors"][0]
	historical["installed_day"] = 10
	historical["reserve"] = 1
	historical["requested"] = false
	historical["enabled"] = true
	var irrigated: Dictionary = Checkpoint.restore(dry)
	check(not irrigated.is_empty() and advance(irrigated),"actual dry midnight")
	if irrigated.is_empty():
		quit(1)
		return
	farm = irrigated["agriculture"]
	var report: Dictionary = farm.collector_view(1)
	check(report["reserve"] == 0 and report["last_collected"] == 0 and report["last_used"] == 1 and not report["enabled"],"one unit conserved and off request latches after interval")
	check(farm.plot_view(A)["growth"] == 1 and farm.plot_view(B)["growth"] == 0 and farm.plot_view(B)["dry_days"] == 1 and farm.plot_view(C)["dry_days"] == 1,"stable crop order and insufficient reserve")
	check(not irrigated["survival"].water_crop(1,B),"empty reserve and potable stock deny manual irrigation")
	var delayed: Dictionary = dry.duplicate(true)
	historical = delayed["agriculture_state"]["agriculture"]["collectors"][0]
	historical["requested"] = true
	historical["enabled"] = false
	var late: Dictionary = Checkpoint.restore(delayed)
	check(not late.is_empty() and advance(late) and late["agriculture"].collector_view(1)["reserve"] == 1 and late["agriculture"].collector_view(1)["enabled"] and late["agriculture"].plot_view(A)["dry_days"] == 1,"late on request cannot irrigate retrospectively")
	var skipped: Dictionary = Checkpoint.restore(dry)
	check(not skipped.is_empty() and skipped["bases"].abandon(1) and advance(skipped) and skipped["agriculture"].collector_view(1)["reserve"] == 1 and skipped["agriculture"].collector_view(1)["last_used"] == 0,"abandoned irrigation disabled")
	var after: Dictionary = capture(irrigated)
	check(not after.is_empty(),"capture after automatic irrigation")
	var split: Dictionary = Checkpoint.split(after)
	check(split["collectors"].size() == 1 and Checkpoint.combine(split["legacy"],split["collectors"]) == after,"exact reservoir overlay")
	check(Previous.restore({"schema":14,"agriculture_state":after["agriculture_state"]}).is_empty(),"schema 14 cannot downgrade")
	var rows: Array = split["collectors"].duplicate(true)
	rows.append(rows[0].duplicate(true))
	check(Checkpoint.combine(split["legacy"],rows).is_empty(),"duplicate collector rejected")
	for mode in range(6):
		var invalid: Dictionary = after["agriculture_state"]["agriculture"].duplicate(true)
		var bad: Dictionary = invalid["collectors"][0]
		match mode:
			0: bad["reserve"] = 13
			1: bad["installed_day"] = 16
			2: bad["last_used"] = -1
			3: bad["id"] = 99
			4: bad["last_collected"] = 1
			5: bad["enabled"] = 1
		check(not farm.restore(invalid) and farm.snapshot() == after["agriculture_state"]["agriculture"],"invalid reservoir atomic %d" % mode)
	var bytes: PackedByteArray = Codec.encode(after,7)
	check(not bytes.is_empty() and Codec.encode(after,7) == bytes and Codec.decode(bytes,7).get("state") == after,"canonical schema 15")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and OldCodec.decode(bytes,7)["status"] != "ok","generation and downgrade protection")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(7):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,Bases.MAX_BASES+1)
			1: body.encode_s32(offset,999)
			2: body.encode_s32(offset+4,-1)
			3: body.encode_s32(offset+8,13)
			4: body.encode_s32(offset+12,8)
			5: body.encode_s32(16,2147483647)
			6: body.encode_s32(offset+20,13)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == "corrupt","forged record %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-water-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,OldCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(legacy).get("generation") == 1 and new_store.load_latest().get("state") == legacy,"read previous generation")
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
	print("OZ_SHELTER_WATER_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_WATER_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
