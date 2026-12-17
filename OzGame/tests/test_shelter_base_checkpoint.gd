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
const Bases = preload("res://shelter/base_registry.gd")
const BaseCheckpoint = preload("res://shelter/base_checkpoint.gd")
const Codec = preload("res://shelter/base_codec.gd")
const OldCodec = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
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

	var bases = Bases.new()
	check(bases.configure(actors),"configure territory")
	check(bases.create_base(Rect2i(10,3,2,2)) == 1 and bases.abandon(1),"abandoned base retains gate")
	check(walk_to(actors,Vector2i(368,112)) and bases.create_base(Rect2i(11,3,1,1)) == 0,"overlap refused")
	check(walk_to(actors,Vector2i(400,112)) and bases.create_base(Rect2i(12,3,2,2)) == 2,"second base")
	player["position"] = Vector2(400,112)
	var old: Dictionary = Checkpoint.capture(sim,survival,site,player)
	var full: Dictionary = BaseCheckpoint.capture(sim,survival,site,bases,player)
	check(not full.is_empty() and full.get("schema") == 6,"capture schema 6")
	if full.is_empty() or old.is_empty():
		quit(1)
		return
	check(full["shelter"] == old and full["territory"]["active_id"] == 2,"all domains")
	check(not full["territory"]["bases"][0]["claimed"] and full["shelter"]["structures"][cell]["hp"] == 115,"abandoned structures intact")
	var restored: Dictionary = BaseCheckpoint.restore(full)
	check(not restored.is_empty(),"restore")
	if restored.is_empty():
		quit(1)
		return
	check(BaseCheckpoint.capture(restored["simulation"],restored["survival"],restored["site"],restored["bases"],player) == full,"exact roundtrip")
	check(BaseCheckpoint.capture(sim,survival,site,restored["bases"],player).is_empty(),"foreign registry rejected")
	var migrated: Dictionary = BaseCheckpoint.restore(old)
	check(not migrated.is_empty() and migrated["bases"].snapshot()["bases"].is_empty(),"legacy restores with empty territory")
	check(Checkpoint.capture(migrated["simulation"],migrated["survival"],migrated["site"],player) == old,"legacy domains intact")
	var bytes: PackedByteArray = Codec.encode(full,2)
	check(not bytes.is_empty(),"encode")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(bytes,2).get("state") == full and Codec.encode(full,2) == bytes,"canonical binary")
	check(Codec.decode(OldCodec.encode(old,1),1).get("state") == old,"old binary read unchanged")
	check(OldCodec.decode(bytes,2)["status"] != "ok" and Codec.encode(old,1).is_empty(),"no downgrade or implicit legacy write")
	check(Codec.decode(bytes,1)["status"] == "corrupt","generation mismatch")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(7):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,33)
			1: body.encode_s32(24,1)
			2: body.encode_s32(offset+16,2)
			3: body.encode_s32(offset+8,17)
			4: body.encode_s32(offset+Codec.ROW_SIZE,10)
			5: body.encode_s32(16,2147483647)
			6: body.encode_s32(4,7)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,2)["status"] == ("incompatible" if mode == 6 else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-shelter-base-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store = Store.new(directory,OldCodec)
	var new_store = Store.new(directory,Codec)
	check(old_store.save(old).get("generation") == 1,"legacy generation")
	check(new_store.load_latest().get("state") == old,"read before migration")
	check(new_store.save(full).get("generation") == 2 and new_store.load_latest().get("state") == full,"append upgraded generation")
	check(old_store.load_latest()["status"] in ["incompatible","limit"],"old reader refuses newer generation")
	check(old_store.save(old)["status"] in ["incompatible","limit"],"old writer cannot overwrite newer")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and new_store.load_latest().get("state") == old and new_store.load_latest().get("recovered",false),"recover previous legacy generation")
	check(new_store.save(full).get("generation") == 3,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_BASE_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_BASE_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
