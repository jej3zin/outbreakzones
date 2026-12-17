extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Checkpoint = preload("res://shelter/play_checkpoint.gd")
const Codec = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const OldCodec = preload("res://survival/play_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/play_store.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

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
	var cell := Vector3i(10,3,0)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":Clock.TICKS_PER_DAY-1}), "clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6), "actors")
	check(actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO), "owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120), "AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site), "attach")
	var survival: RefCounted = Policy.build(clock,actors)
	if survival == null:
		check(false,"policy")
		quit(1)
		return
	check(survival.take(2,"wood",4) and survival.take(2,"scrap",2), "real loot")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(336,80)), "walk to site")
	check(survival.build_shelter(site,cell,"gate") and site.damage_structure(cell,35), "damaged gate")
	check(survival.set_shelter_gate(site,cell,true) and walk_to(actors,Placement.center(cell)), "owner inside open gate")
	var player := {"id":1,"position":Vector2(Placement.center(cell)),"zoom":2}
	var state: Dictionary = Checkpoint.capture(sim,survival,site,player)
	check(not state.is_empty() and state.get("schema") == 5, "capture")
	if state.is_empty():
		quit(1)
		return

	var bytes: PackedByteArray = Codec.encode(state,1)
	check(not bytes.is_empty(), "encode")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,1).get("state") == state, "exact binary roundtrip")
	check(Codec.encode(state,1) == bytes, "canonical encoding")
	check(Codec.decode(bytes,2)["status"] == "corrupt", "generation mismatch")
	check(Codec.encode(state,0).is_empty(), "invalid generation")
	check(OldCodec.encode(state,1).is_empty() and OldCodec.decode(bytes,1)["status"] != "ok", "legacy profile isolation")
	check(ShelterStore.DIRECTORY == "user://shelter-play/v1", "dedicated profile")
	var corrupt: PackedByteArray = bytes.duplicate()
	corrupt[Codec.HEADER_SIZE] ^= 1
	check(Codec.decode(corrupt,1)["status"] == "corrupt", "digest mismatch")
	check(Codec.decode(bytes.slice(0,bytes.size()-1),1)["status"] == "corrupt", "truncation")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(7):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,513)
			1: body.encode_s32(offset+Codec.METER_WORDS*4,-1)
			2: body.encode_s32(offset+Codec.EXTRA_SIZE,999)
			3: body.encode_s32(offset+Codec.EXTRA_SIZE+8,99)
			4: body.encode_s32(offset+Codec.EXTRA_SIZE+12,0)
			5: body.encode_s32(offset+Codec.EXTRA_SIZE+16,2)
			6: body.encode_s32(16,2147483647)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,1)["status"] == "corrupt", "reject forged field %d" % mode)
	var future: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
	future.encode_s32(4,6)
	future.append_array(Legacy.digest(future))
	check(Codec.decode(future,1)["status"] == "incompatible", "future schema")
	var directory := ProjectSettings.globalize_path("user://oz-shelter-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,Codec)
	check(store.load_latest()["status"] == "missing", "empty profile")
	check(store.save(state).get("generation") == 1, "first generation")
	check(store.save(state["play"])["status"] == "invalid", "reject legacy save")
	check(DirAccess.make_dir_absolute(directory.path_join(Store.WRITE_LOCK)) == OK, "fixture writer lock")
	check(store.save(state)["status"] == "writer_locked", "concurrent writer rejected")
	check(DirAccess.remove_absolute(directory.path_join(Store.WRITE_LOCK)) == OK, "release fixture lock")
	check(sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,false,false,false), "midnight")
	var second: Dictionary = Checkpoint.capture(sim,survival,site,player)
	check(not second.is_empty() and second != state, "changed state")
	check(store.save(second).get("generation") == 2 and store.load_latest().get("state") == second, "latest complete generation")
	var path := directory.path_join("outbreak-00000002.ozsave")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and store.load_latest().get("state") == state and store.load_latest().get("recovered",false), "recover previous generation")
	var restored: Dictionary = Checkpoint.restore(store.load_latest()["state"])
	check(not restored.is_empty(), "restored disk checkpoint")
	if not restored.is_empty():
		check(restored["simulation"].tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,false,false,false), "resume")
		check(Checkpoint.capture(restored["simulation"],restored["survival"],restored["site"],player) == second, "deterministic continuation")
	check(store.save(second).get("generation") == 3, "no overwrite of corrupt generation")
	var future3: PackedByteArray = Codec.encode(second,3)
	if not future3.is_empty():
		future3 = future3.slice(0,future3.size()-Codec.DIGEST_SIZE)
		future3.encode_s32(4,6)
		future3.append_array(Legacy.digest(future3))
		var newer := FileAccess.open(directory.path_join("outbreak-00000003.ozsave"),FileAccess.WRITE)
		if newer != null:
			newer.store_buffer(future3)
			newer.close()
		check(newer != null and store.load_latest()["status"] == "incompatible", "future schema no fallback")
		check(store.save(second)["status"] == "incompatible", "future schema no overwrite")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_DISK_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_DISK_PASS")
	quit(0 if failures == 0 else 1)
