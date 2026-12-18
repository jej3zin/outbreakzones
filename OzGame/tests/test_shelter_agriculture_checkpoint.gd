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
const Farm = preload("res://shelter/base_agriculture.gd")
const Checkpoint = preload("res://shelter/agriculture_checkpoint.gd")
const Codec = preload("res://shelter/agriculture_codec.gd")
const PowerCodec = preload("res://shelter/power_codec.gd")
const ReinforcementCodec = preload("res://shelter/reinforcement_codec.gd")
const MaintenanceCodec = preload("res://shelter/maintenance_codec.gd")
const BaseCodec = preload("res://shelter/base_codec.gd")
const PlayCodec = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const CELL := Vector3i(10,3,0)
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
	var survival: RefCounted = Policy.build(clock,actors)
	check(survival != null and survival.take(1,"food",3) and survival.take(1,"water",3),"actual supplies")
	check(walk_to(actors,Vector2i(64,32)) and survival.take(2,"wood",2) and survival.take(2,"scrap",1),"construction supplies")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,TARGET) and bases.create_base(Rect2i(8,0,4,4)) == 1,"local territory")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival) and survival.transfer_base_stock(1,"food",3,true) and survival.transfer_base_stock(1,"water",3,true),"local stock")
	var grid: RefCounted = survival.create_power(bases)
	check(grid != null and sim.attach_power(grid,survival),"power")
	var farm: RefCounted = survival.create_agriculture(bases,site)
	check(farm != null and sim.attach_agriculture(farm,survival),"farm")
	check(survival.create_agriculture(bases,site) == null and not sim.attach_agriculture(farm,survival),"single authority")
	return {"clock":clock,"simulation":sim,"survival":survival,"site":site,"bases":bases,"maintenance":upkeep,"power":grid,"agriculture":farm,"player":{"id":1,"position":Vector2(TARGET),"zoom":2}}

func capture(world: Dictionary) -> Dictionary:
	return Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

func advance(world: Dictionary) -> bool:
	return world["simulation"].tick_survival(Vector2i.ZERO,world["survival"],Session.Activity.REST,true,false,false)

func _initialize() -> void:
	var world: Dictionary = fixture(3)
	var survival: RefCounted = world["survival"]
	var farm: RefCounted = world["agriculture"]
	var sim: RefCounted = world["simulation"]
	var site: RefCounted = world["site"]
	var stock: RefCounted = world["maintenance"]
	check(survival.plant_crop(1,CELL) and survival.water_crop(1,CELL),"session plant and water")
	check(site.crop_occupied(CELL) and stock.stock_view(1)["counts"] == {"food":2,"water":1},"stock and guard")
	var pack: Dictionary = survival.status_view()["pack"]
	check(not survival.build_shelter(site,CELL,"barricade") and not site.build(survival.get("_supplies"),CELL,"barricade") and survival.status_view()["pack"] == pack,"construction veto in both authority paths")
	check(not survival.harvest_crop(1,CELL) and not sim.tick(Vector2i.ZERO),"immature and alternate scheduler refused")
	world["clock"].set_paused(true)
	check(not survival.plant_crop(1,Vector3i(11,3,0)) and not survival.water_crop(1,CELL) and not advance(world),"pause")
	world["clock"].set_paused(false)
	var planted: Dictionary = capture(world)
	check(planted.get("schema") == 10 and planted["agriculture"]["plots"].size() == 1,"schema 10 capture")
	if planted.is_empty():
		quit(1)
		return
	var migrated9: Dictionary = planted["power_state"]
	var migrated8: Dictionary = migrated9["reinforcement_state"]
	var migrated7: Dictionary = migrated8["maintenance_state"]
	var migrated6: Dictionary = migrated7["bases"]
	var migrated5: Dictionary = migrated6["shelter"]
	var codecs: Array = [PlayCodec,BaseCodec,MaintenanceCodec,ReinforcementCodec,PowerCodec]
	var states: Array = [migrated5,migrated6,migrated7,migrated8,migrated9]
	for i in range(states.size()):
		var migrated: Dictionary = Checkpoint.restore(states[i])
		check(not migrated.is_empty() and migrated["agriculture"].snapshot() == {"schema":1,"day":3,"plots":[]},"legacy empty farm %d" % i)
		check(Codec.decode(codecs[i].encode(states[i],i+1),i+1).get("state") == states[i],"legacy codec %d" % i)
	var restored: Dictionary = Checkpoint.restore(planted)
	check(not restored.is_empty() and capture(restored) == planted and restored["site"].crop_occupied(CELL),"exact restore, attached crop guard")
	if restored.is_empty():
		quit(1)
		return
	check(Checkpoint.capture(sim,survival,site,world["bases"],stock,world["power"],restored["agriculture"],world["player"]).is_empty(),"foreign farm rejected")
	check(not sim.tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,true,false,false),"foreign session")
	check(advance(world) and advance(restored) and capture(world) == capture(restored),"real tick at midnight, deterministic")
	check(farm.plot_view(CELL)["growth"] == 0 and stock.snapshot()["day"] == 4 and farm.snapshot()["day"] == 4 and world["power"].snapshot()["slot"] == 24,"same planting day skipped, daily maintenance and power aligned")
	# Restore an explicitly staged historical, partially mature crop one tick
	# before midnight. The real scheduler, not a test-only clock jump, finishes it.
	var older: Dictionary = planted.duplicate(true)
	older["agriculture"]["plots"][0]["planted_day"] = 0
	older["agriculture"]["plots"][0]["growth"] = 2
	var ripe: Dictionary = Checkpoint.restore(older)
	check(not ripe.is_empty(),"historical growth fixture")
	if not ripe.is_empty():
		check(advance(ripe) and ripe["agriculture"].plot_view(CELL)["growth"] == 3,"actual full-day settlement matures")
		check(ripe["survival"].harvest_crop(1,CELL) and not ripe["survival"].harvest_crop(1,CELL) and ripe["maintenance"].stock_view(1)["counts"] == {"food":5,"water":1},"exact yield once")
		check(not ripe["site"].crop_occupied(CELL) and ripe["survival"].build_shelter(ripe["site"],CELL,"barricade"),"released tile buildable")
	var bytes: PackedByteArray = Codec.encode(planted,6)
	check(not bytes.is_empty() and Codec.encode(planted,6) == bytes and Codec.decode(bytes,6).get("state") == planted,"canonical binary")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.encode(migrated9,5).is_empty() and PowerCodec.decode(bytes,6)["status"] != "ok","old writer cannot downgrade")
	check(Codec.decode(bytes,7)["status"] == "corrupt","wrong generation")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(13):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,129)
			1: body.encode_s32(24,999)
			2: body.encode_s32(offset,100)
			3: body.encode_s32(offset+8,1)
			4: body.encode_s32(offset+12,99)
			5: body.encode_s32(offset+16,3)
			6: body.encode_s32(offset+20,5)
			7: body.encode_s32(offset+24,3)
			8: body.encode_s32(offset+28,4)
			9: body.encode_s32(16,2147483647)
			10: body.encode_s32(4,11)
			11: body.encode_s32(12,2)
			12: body.encode_s32(20,-1)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,6)["status"] == ("incompatible" if mode in [10,11] else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-agriculture-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var s9 = Store.new(directory,PowerCodec)
	var s10 = Store.new(directory,Codec)
	check(s9.save(migrated9).get("generation") == 1 and s10.load_latest().get("state") == migrated9,"legacy disk")
	check(s10.save(planted).get("generation") == 2 and s10.load_latest().get("state") == planted,"append schema 10")
	check(s9.load_latest()["status"] in ["incompatible","limit"] and s9.save(migrated9)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and s10.load_latest().get("state") == migrated9 and s10.load_latest().get("recovered",false),"recover schema 9")
	check(s10.save(planted).get("generation") == 3,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_AGRICULTURE_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_AGRICULTURE_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
