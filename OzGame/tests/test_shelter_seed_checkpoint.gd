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
const Checkpoint = preload("res://shelter/seed_checkpoint.gd")
const PreviousCheckpoint = preload("res://shelter/agriculture_checkpoint.gd")
const Codec = preload("res://shelter/seed_codec.gd")
const PreviousCodec = preload("res://shelter/agriculture_codec.gd")
const PowerCodec = preload("res://shelter/power_codec.gd")
const ReinforcementCodec = preload("res://shelter/reinforcement_codec.gd")
const MaintenanceCodec = preload("res://shelter/maintenance_codec.gd")
const BaseCodec = preload("res://shelter/base_codec.gd")
const PlayCodec = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const A := Vector3i(10,3,0)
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

func fixture() -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	check(clock.restore({"schema":1,"day_index":4,"tick_of_day":Clock.TICKS_PER_DAY-1}),"clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors,Policy.SEED_VERSION)
	check(survival != null and survival.uses_seed_catalog(),"extended trusted topology")
	check(not survival.take(4,"seed",1) and survival.take(1,"food",3) and survival.take(1,"water",3),"remote seed blocked; real supplies")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL) and survival.take(4,"seed",6) and not survival.take(4,"seed",1),"limited starter cache")
	check(survival.deposit(4,"food",1) and survival.deposit(4,"water",1),"new source may hold other items")
	check(not survival.consume("seed") and survival.status_view()["pack"]["counts"]["seed"] == 6,"seeds are not food")
	check(walk_to(actors,Vector2i(32,32)) and survival.deposit(1,"seed",1),"seed in source 1")
	check(walk_to(actors,Vector2i(64,32)) and survival.deposit(2,"seed",1),"seed in source 2")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(96,80)) and survival.deposit(3,"seed",1),"seed in source 3")
	check(walk_to(actors,TARGET) and bases.create_base(Rect2i(10,2,1,2)) == 1,"first base")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival) and upkeep.uses_seed_catalog(),"seed-enabled stock")
	var grid: RefCounted = survival.create_power(bases)
	check(grid != null and sim.attach_power(grid,survival),"power")
	var farm: RefCounted = survival.create_agriculture(bases,site)
	check(farm != null and sim.attach_agriculture(farm,survival),"farm")
	check(survival.transfer_base_stock(1,"food",1,true) and survival.transfer_base_stock(1,"water",1,true),"food and water only")
	var stock_before: Dictionary = upkeep.snapshot()
	check(not survival.plant_crop(1,A) and upkeep.snapshot() == stock_before and not farm.has_plot(A),"food is not seed, no partial debit")
	check(survival.transfer_base_stock(1,"seed",1,true) and survival.plant_crop(1,A) and upkeep.stock_view(1)["counts"] == {"food":1},"seed and water, food preserved")
	check(survival.transfer_base_stock(1,"water",1,true) and survival.water_crop(1,A) and upkeep.stock_view(1)["counts"] == {"food":1},"watering paid")
	check(walk_to(actors,Vector2i(400,80)) and bases.create_base(Rect2i(12,2,1,2)) == 2 and survival.transfer_base_stock(2,"seed",1,true),"seed-only stock")
	check(walk_to(actors,TARGET) and not survival.transfer_base_stock(2,"seed",1,false),"remote stock blocked")
	return {"clock":clock,"simulation":sim,"survival":survival,"site":site,"bases":bases,"maintenance":upkeep,"power":grid,"agriculture":farm,"player":{"id":1,"position":Vector2(TARGET),"zoom":2}}

func capture(world: Dictionary) -> Dictionary:
	return Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

func base_rows(state: Dictionary) -> Array:
	return state["agriculture_state"]["power_state"]["reinforcement_state"]["maintenance_state"]["maintenance"]["stocks"]

func advance(world: Dictionary) -> bool:
	return world["simulation"].tick_survival(Vector2i.ZERO,world["survival"],Session.Activity.REST,true,false,false)

func _initialize() -> void:
	check(Catalog.definition("seed") == {"mass_g":10,"volume_ml":20,"max_quantity":50},"native catalog")
	# The extra source must never invalidate any legacy structure or crop.
	var safe: bool = true
	for y in range(-1,5):
		for x in range(-1,5):
			var cell := Vector3i(x,y,0)
			if Placement.allowed_cell(cell) and Placement.footprint(cell).grow(Placement.CLEARANCE).has_point(Vector2(Policy.SEED_SOURCE_PIXEL)):
				safe = false
	check(safe,"migration cache cannot overlap legal construction")
	var world: Dictionary = fixture()
	var state: Dictionary = capture(world)
	check(state.get("schema") == 11,"schema 11 capture")
	if state.is_empty():
		quit(1)
		return
	var split: Dictionary = Checkpoint.split(state)
	check(split["amounts"] == [1,1,1,1] and split["source"] == {"food":1,"water":1} and split["base_seeds"] == [{"id":2,"amount":1}],"all inventory locations and seed-only base represented")
	check(Checkpoint.combine(split["legacy"],split["amounts"],split["source"],split["base_seeds"]) == state,"exact extension roundtrip")
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty() and capture(restored) == state and restored["maintenance"].stock_view(2)["counts"] == {"seed":1},"exact loaded stock")
	check(PreviousCodec.encode(state["agriculture_state"],1).is_empty() and Checkpoint.restore(state["agriculture_state"]).is_empty(),"extended topology cannot masquerade as legacy")
	var older: Dictionary = split["legacy"]
	var v9: Dictionary = older["power_state"]
	var v8: Dictionary = v9["reinforcement_state"]
	var v7: Dictionary = v8["maintenance_state"]
	var v6: Dictionary = v7["bases"]
	var v5: Dictionary = v6["shelter"]
	var states: Array = [v5,v6,v7,v8,v9,older]
	var codecs: Array = [PlayCodec,BaseCodec,MaintenanceCodec,ReinforcementCodec,PowerCodec,PreviousCodec]
	for i in range(states.size()):
		var migrated: Dictionary = Checkpoint.restore(states[i])
		check(not migrated.is_empty() and migrated["survival"].uses_seed_catalog(),"migrate schema %d" % (i+5))
		if not migrated.is_empty():
			var upgraded: Dictionary = capture(migrated)
			var projection: Dictionary = Checkpoint.split(upgraded)
			check(projection["source"] == {"seed":Policy.STARTER_SEEDS} and projection["amounts"] == [0,0,0,0] and projection["base_seeds"].is_empty(),"one starter cache; no invented old inventory")
			if i == 5:
				check(projection["legacy"] == older,"schema 10 complete history preserved")
		check(Codec.decode(codecs[i].encode(states[i],i+1),i+1).get("state") == states[i],"legacy codec %d" % (i+5))
	var legacy: Dictionary = PreviousCheckpoint.restore(older)
	check(not legacy.is_empty() and not legacy["survival"].uses_seed_catalog(),"legacy remains legacy until upgrade")
	var forged_legacy: Dictionary = older.duplicate(true)
	forged_legacy["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["shelter"]["survival"]["supplies"]["pack"]["counts"]["seed"] = 1
	check(PreviousCheckpoint.restore(forged_legacy).is_empty() and PreviousCodec.encode(forged_legacy,1).is_empty(),"legacy pack cannot silently absorb seeds")
	forged_legacy = older.duplicate(true)
	forged_legacy["power_state"]["reinforcement_state"]["maintenance_state"]["maintenance"]["stocks"][0]["inventory"]["counts"]["seed"] = 1
	check(PreviousCheckpoint.restore(forged_legacy).is_empty() and PreviousCodec.encode(forged_legacy,1).is_empty(),"legacy base stock cannot silently absorb seeds")

	# Stage a historical paid crop for the next real midnight. Yield is a
	# single multi-item inventory transaction, including capacity of both.
	var historical: Dictionary = state.duplicate(true)
	historical["agriculture_state"]["agriculture"]["plots"][0]["planted_day"] = 0
	historical["agriculture_state"]["agriculture"]["plots"][0]["growth"] = 3
	for mode in range(2):
		var full: Dictionary = historical.duplicate(true)
		if mode == 0:
			base_rows(full)[0]["inventory"]["counts"]["food"] = 19
		else:
			base_rows(full)[0]["inventory"]["counts"]["seed"] = 49
		var candidate: Dictionary = Checkpoint.restore(full)
		check(not candidate.is_empty(),"capacity fixture %d" % mode)
		if not candidate.is_empty():
			check(not candidate["survival"].harvest_crop(1,A) and capture(candidate) == full,"atomic yield on either quantity cap %d" % mode)
	var ripe: Dictionary = Checkpoint.restore(historical)
	check(not ripe.is_empty() and advance(ripe) and ripe["agriculture"].plot_view(A)["growth"] == 3,"actual midnight, ready crop")
	check(ripe["survival"].harvest_crop(1,A) and ripe["maintenance"].stock_view(1)["counts"] == {"food":4,"seed":2} and not ripe["survival"].harvest_crop(1,A),"balanced food and seed yield, no duplicate")
	var harvested: Dictionary = capture(ripe)
	check(Checkpoint.split(harvested)["base_seeds"] == [{"id":1,"amount":2},{"id":2,"amount":1}],"stable sorted seed rows")

	var bytes: PackedByteArray = Codec.encode(state,7)
	check(not bytes.is_empty() and Codec.encode(state,7) == bytes and Codec.decode(bytes,7).get("state") == state,"canonical binary and roundtrip")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,8)["status"] == "corrupt" and PreviousCodec.decode(bytes,7)["status"] != "ok","generation and downgrade guards")
	var start: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(12):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,33)
			1: body.encode_s32(start,-1)
			2: body.encode_s32(start+4,51)
			3: body.encode_s32(start+16,-1)
			4: body.encode_s32(start+16+4*4,20) # wood exceeds new source capacity
			5: body.encode_s32(start+Codec.FIXED_SIZE,99)
			6: body.encode_s32(start+Codec.FIXED_SIZE+4,0)
			7: body.encode_s32(start+Codec.FIXED_SIZE+4,51)
			8: body.encode_s32(16,2147483647)
			9: body.encode_s32(4,12)
			10: body.encode_s32(12,3)
			11: body.encode_s32(20,-1)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,7)["status"] == ("incompatible" if mode in [9,10] else "corrupt"),"forged field %d" % mode)
	var full_pack: Dictionary = older.duplicate(true)
	full_pack["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["shelter"]["survival"]["supplies"]["pack"]["counts"] = {"water":20,"stone":2,"scrap":2}
	check(not PreviousCheckpoint.restore(full_pack).is_empty() and Checkpoint.combine(full_pack,[1,0,0,0],{},[]).is_empty(),"combined old plus seed inventory mass overflow")
	check(Checkpoint.combine(older,[0,0,0,0],{},[{"id":2,"amount":1},{"id":2,"amount":1}]).is_empty(),"duplicate base extension")
	var directory := ProjectSettings.globalize_path("user://oz-seed-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,PreviousCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(older).get("generation") == 1 and new_store.load_latest().get("state") == older,"old generation readable")
	check(new_store.save(state).get("generation") == 2 and new_store.load_latest().get("state") == state,"append new generation")
	check(old_store.load_latest()["status"] in ["incompatible","limit"] and old_store.save(older)["status"] in ["incompatible","limit"],"old writer refuses")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and new_store.load_latest().get("state") == older and new_store.load_latest().get("recovered",false),"recovery without overwriting older file")
	check(new_store.save(harvested).get("generation") == 3 and new_store.load_latest().get("state") == harvested,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_SEED_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_SEED_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
