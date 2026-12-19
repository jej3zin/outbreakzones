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
const Power = preload("res://shelter/base_power.gd")
const Checkpoint = preload("res://shelter/power_checkpoint.gd")
const Previous = preload("res://shelter/reinforcement_checkpoint.gd")
const MaintenanceCheckpoint = preload("res://shelter/maintenance_checkpoint.gd")
const BaseCheckpoint = preload("res://shelter/base_checkpoint.gd")
const PlayCheckpoint = preload("res://shelter/play_checkpoint.gd")
const Codec = preload("res://shelter/power_codec.gd")
const PreviousCodec = preload("res://shelter/reinforcement_codec.gd")
const MaintenanceCodec = preload("res://shelter/maintenance_codec.gd")
const BaseCodec = preload("res://shelter/base_codec.gd")
const PlayCodec = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target-pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
	return false

func fixture(tick_of_day: int) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":tick_of_day}),"clock fixture")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors)
	if survival == null:
		check(false,"policy")
		return {}
	check(bases.create_base(Rect2i(1,0,3,3)) == 1 and survival.take(2,"wood",1) and survival.take(2,"scrap",2),"claim and source")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(96,80)) and survival.take(3,"scrap",4),"second source")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival) and survival.transfer_base_stock(1,"wood",1,true) and survival.transfer_base_stock(1,"scrap",6,true),"actual stock")
	if upkeep == null:
		return {}
	return {"clock":clock,"simulation":sim,"survival":survival,"site":site,"bases":bases,"maintenance":upkeep,"player":{"id":1,"position":Vector2(96,80),"zoom":2}}

func capture(world: Dictionary) -> Dictionary:
	return Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["player"])

func attach_and_install(world: Dictionary) -> bool:
	var survival: RefCounted = world["survival"]
	var sim: RefCounted = world["simulation"]
	var grid: RefCounted = survival.create_power(world["bases"])
	check(grid != null and survival.create_power(world["bases"]) == null and sim.attach_power(grid,survival) and not sim.attach_power(grid,survival),"single attached authority")
	if grid == null:
		return false
	world["power"] = grid
	check(survival.install_base_power(1,Power.Device.SOLAR) and survival.install_base_power(1,Power.Device.BATTERY) and survival.install_base_power(1,Power.Device.LAMP) and survival.set_base_lamp(1,true),"stock-funded installation and request")
	check(world["maintenance"].stock_view(1)["counts"].is_empty(),"actual stock consumed")
	return true

func advance(world: Dictionary) -> bool:
	return world["simulation"].tick_survival(Vector2i.ZERO,world["survival"],Session.Activity.REST,true,false,false)

func _initialize() -> void:
	var world: Dictionary = fixture(3*Power.SLOT_TICKS-1)
	if world.is_empty():
		quit(1)
		return
	var old5: Dictionary = PlayCheckpoint.capture(world["simulation"],world["survival"],world["site"],world["player"])
	var old6: Dictionary = BaseCheckpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["player"])
	var old7: Dictionary = MaintenanceCheckpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["player"])
	var old8: Dictionary = Previous.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["player"])
	check(not old5.is_empty() and not old6.is_empty() and not old7.is_empty() and not old8.is_empty(),"legacy fixtures")
	if not attach_and_install(world):
		quit(1)
		return
	var state: Dictionary = capture(world)
	check(state.get("schema") == 9 and state.get("power",{}).get("grids",[]).size() == 1,"schema 9 full capture")
	if state.is_empty():
		quit(1)
		return
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty(),"restore")
	if restored.is_empty():
		quit(1)
		return
	check(capture(restored) == state,"exact snapshot roundtrip")
	check(Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],restored["power"],world["player"]).is_empty(),"foreign grid rejected")
	check(not world["simulation"].tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,true,false,false),"foreign session cannot tick")
	check(not world["simulation"].tick(Vector2i.ZERO),"bare clock tick refused")
	world["clock"].set_paused(true)
	check(not world["survival"].set_base_lamp(1,false) and not advance(world),"pause")
	world["clock"].set_paused(false)
	check(advance(world) and advance(restored),"actual noon tick in both")
	check(world["power"].grid_view(1)["active"] == 7 and world["power"].grid_view(1)["generated"] == 0 and capture(world) == capture(restored),"no retroactive daylight")
	var ok: bool = true
	for i in range(Power.SLOT_TICKS):
		if not advance(world):
			ok = false
			break
	check(ok and world["clock"].tick_of_day() == 4*Power.SLOT_TICKS,"full interval via real scheduler")
	var output: int = Power.generation_for_slot(3)
	var row: Dictionary = world["power"].grid_view(1)
	check(row["generated"] == output and row["served"] == (output >= Power.LAMP_DEMAND) and row["charge"] == output-(Power.LAMP_DEMAND if output >= Power.LAMP_DEMAND else 0),"real climate production and load")
	check(advance(world) and world["power"].grid_view(1) == row,"no repeat next tick")
	var later: Dictionary = capture(world)
	check(not later.is_empty() and not Checkpoint.restore(later).is_empty(),"nonzero output checkpoint")
	var midnight: Dictionary = fixture(Clock.TICKS_PER_DAY-1)
	if not midnight.is_empty() and attach_and_install(midnight):
		check(advance(midnight) and midnight["clock"].day_index() == 1 and midnight["maintenance"].snapshot()["day"] == 1 and midnight["power"].snapshot()["slot"] == 6,"upkeep before power at midnight")
		check(midnight["power"].grid_view(1)["active"] == 7 and not midnight["power"].grid_view(1)["served"],"midnight activation")
	else:
		check(false,"midnight fixture")
	for legacy in [old5,old6,old7,old8]:
		var migrated: Dictionary = Checkpoint.restore(legacy)
		check(not migrated.is_empty() and migrated["power"].snapshot() == {"schema":1,"slot":2,"grids":[]},"legacy migration starts empty")
	var bytes: PackedByteArray = Codec.encode(state,5)
	check(not bytes.is_empty() and Codec.encode(state,5) == bytes and Codec.decode(bytes,5).get("state") == state,"canonical binary")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(PlayCodec.encode(old5,1),1).get("state") == old5 and Codec.decode(BaseCodec.encode(old6,2),2).get("state") == old6 and Codec.decode(MaintenanceCodec.encode(old7,3),3).get("state") == old7 and Codec.decode(PreviousCodec.encode(old8,4),4).get("state") == old8,"four legacy codecs")
	check(Codec.encode(old8,4).is_empty() and PreviousCodec.decode(bytes,5)["status"] != "ok","no downgrade")
	check(Codec.decode(bytes,6)["status"] == "corrupt","generation mismatch")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(9):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,33)
			1: body.encode_s32(24,123)
			2: body.encode_s32(offset,99)
			3: body.encode_s32(offset+4,8)
			4: body.encode_s32(offset+12,25)
			5: body.encode_s32(offset+20,8)
			6: body.encode_s32(16,2147483647)
			7: body.encode_s32(4,10)
			8: body.encode_s32(12,2)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,5)["status"] == ("incompatible" if mode in [7,8] else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-power-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var s8 = Store.new(directory,PreviousCodec)
	var s9 = Store.new(directory,Codec)
	check(s8.save(old8).get("generation") == 1 and s9.load_latest().get("state") == old8,"legacy disk")
	check(s9.save(state).get("generation") == 2 and s9.load_latest().get("state") == state,"append schema 9")
	check(s8.load_latest()["status"] in ["incompatible","limit"] and s8.save(old8)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and s9.load_latest().get("state") == old8 and s9.load_latest().get("recovered",false),"recover schema 8")
	check(s9.save(state).get("generation") == 3,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_POWER_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_POWER_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
