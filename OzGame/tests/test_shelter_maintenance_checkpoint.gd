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
const Checkpoint = preload("res://shelter/maintenance_checkpoint.gd")
const BaseCheckpoint = preload("res://shelter/base_checkpoint.gd")
const PlayCheckpoint = preload("res://shelter/play_checkpoint.gd")
const Codec = preload("res://shelter/maintenance_codec.gd")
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

func walk_to(actors: RefCounted, target: Vector2i) -> bool:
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

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	var a := Vector3i(10,3,0)
	var b := Vector3i(12,3,0)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":Clock.TICKS_PER_DAY-1}),"clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6),"actors")
	check(actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors)
	if survival == null:
		check(false,"policy")
		quit(1)
		return
	check(survival.take(2,"wood",4) and survival.take(2,"scrap",2),"loot")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(96,80)) and survival.take(3,"wood",2),"extra wood")
	check(walk_to(actors,Vector2i(336,80)) and bases.create_base(Rect2i(10,2,1,2)) == 1 and survival.build_shelter(site,a,"barricade") and site.damage_structure(a,35),"first base")
	check(walk_to(actors,Vector2i(400,80)) and bases.create_base(Rect2i(12,2,1,2)) == 2 and survival.build_shelter(site,b,"barricade") and site.damage_structure(b,35),"second base")
	var player := {"id":1,"position":Vector2(400,80),"zoom":2}
	var old5: Dictionary = PlayCheckpoint.capture(sim,survival,site,player)
	var old6: Dictionary = BaseCheckpoint.capture(sim,survival,site,bases,player)
	check(not old5.is_empty() and not old6.is_empty(),"legacy fixture")
	if old5.is_empty() or old6.is_empty():
		quit(1)
		return
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and survival.create_maintenance(bases,site) == null and sim.attach_maintenance(upkeep,survival) and not sim.attach_maintenance(upkeep,survival),"single authority")
	if upkeep == null:
		quit(1)
		return
	check(not survival.restore(survival.snapshot()),"cannot replace live attached supplies")
	check(survival.transfer_base_stock(2,"wood",1,true) and bases.abandon(2),"abandoned stock")
	check(walk_to(actors,Vector2i(336,80)) and bases.occupy(1) and survival.transfer_base_stock(1,"wood",1,true),"claimed stock")
	player["position"] = Vector2(336,80)
	check(survival.status_view()["pack"]["counts"].is_empty(),"exact pack debit")
	var state: Dictionary = Checkpoint.capture(sim,survival,site,bases,upkeep,player)
	check(not state.is_empty() and state.get("schema") == 7,"schema 7 capture")
	if state.is_empty():
		quit(1)
		return
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty(),"restore")
	if restored.is_empty():
		quit(1)
		return
	check(Checkpoint.capture(restored["simulation"],restored["survival"],restored["site"],restored["bases"],restored["maintenance"],player) == state,"exact roundtrip")
	check(Checkpoint.capture(sim,survival,site,bases,restored["maintenance"],player).is_empty(),"foreign authority refused")
	check(not sim.tick(Vector2i.ZERO) and clock.day_index() == 0,"bare tick blocked with active survival")
	check(not sim.tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,false,false,false) and clock.day_index() == 0,"foreign session cannot advance clock")
	check(sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,false,false,false),"real midnight tick")
	check(clock.day_index() == 1 and site.structure_view(a)["hp"] == 88 and site.structure_view(b)["hp"] == 60,"single wear path plus funded repair")
	check(upkeep.stock_view(1)["counts"].is_empty() and upkeep.stock_view(2)["counts"] == {"wood":1},"one local expense")
	check(sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,false,false,false) and site.structure_view(a)["hp"] == 88,"no repeat wear")
	check(restored["simulation"].tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,false,false,false) and restored["site"].structure_view(a)["hp"] == 88 and restored["site"].structure_view(b)["hp"] == 60,"restored scheduler equivalence")
	clock.set_paused(true)
	check(not survival.transfer_base_stock(1,"wood",1,true) and sim.tick(Vector2i.ZERO) and site.structure_view(a)["hp"] == 88,"pause")
	clock.set_paused(false)
	for legacy in [old5,old6]:
		var migrated: Dictionary = Checkpoint.restore(legacy)
		check(not migrated.is_empty(),"legacy migration")
		if migrated.is_empty():
			continue
		check(migrated["maintenance"].snapshot() == {"schema":1,"day":0,"stocks":[]} and migrated["site"].durability_view() == legacy.get("structures",old5["structures"]),"legacy empty stock, structures preserved")
		check(migrated["bases"].snapshot()["bases"].size() == (0 if legacy["schema"] == 5 else 2),"territory preserved if present")
	var bytes: PackedByteArray = Codec.encode(state,3)
	check(not bytes.is_empty() and Codec.encode(state,3) == bytes and Codec.decode(bytes,3).get("state") == state,"canonical binary")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(PlayCodec.encode(old5,1),1).get("state") == old5 and Codec.decode(BaseCodec.encode(old6,2),2).get("state") == old6,"both legacy binary readers")
	check(Codec.encode(old6,2).is_empty() and BaseCodec.decode(bytes,3)["status"] != "ok","no implicit downgrade")
	check(Codec.decode(bytes,4)["status"] == "corrupt","generation mismatch")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(9):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,33)
			1: body.encode_s32(24,1)
			2: body.encode_s32(offset,99)
			3: body.encode_s32(offset+Codec.ROW_SIZE,1)
			4: body.encode_s32(offset+20,-1)
			5: body.encode_s32(offset+20,999)
			6: body.encode_s32(16,2147483647)
			7: body.encode_s32(4,8)
			8: body.encode_s32(12,2)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,3)["status"] == ("incompatible" if mode in [7,8] else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-maintenance-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var s5 = Store.new(directory,PlayCodec)
	var s6 = Store.new(directory,BaseCodec)
	var s7 = Store.new(directory,Codec)
	check(s5.save(old5).get("generation") == 1 and s6.save(old6).get("generation") == 2,"legacy immutable generations")
	check(s7.load_latest().get("state") == old6,"read previous")
	check(s7.save(state).get("generation") == 3 and s7.load_latest().get("state") == state,"append schema 7")
	check(s6.load_latest()["status"] in ["incompatible","limit"] and s6.save(old6)["status"] in ["incompatible","limit"],"old reader/writer refuse new generation")
	var file := FileAccess.open(directory.path_join("outbreak-00000003.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and s7.load_latest().get("state") == old6 and s7.load_latest().get("recovered",false),"recover previous schema 6")
	check(s7.save(state).get("generation") == 4,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_MAINTENANCE_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_MAINTENANCE_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
