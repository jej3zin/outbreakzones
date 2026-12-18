extends SceneTree
const Construction = preload("res://shelter/construction.gd")
const Inventory = preload("res://survival/inventory.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Checkpoint = preload("res://shelter/reinforcement_checkpoint.gd")
const Previous = preload("res://shelter/maintenance_checkpoint.gd")
const BaseCheckpoint = preload("res://shelter/base_checkpoint.gd")
const PlayCheckpoint = preload("res://shelter/play_checkpoint.gd")
const Codec = preload("res://shelter/reinforcement_codec.gd")
const PreviousCodec = preload("res://shelter/maintenance_codec.gd")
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

func domain() -> void:
	var site = Construction.new()
	var inventory = Inventory.new()
	var a := Vector3i(1,1,0)
	var b := Vector3i(2,1,0)
	var c := Vector3i(3,1,0)
	check(site.configure([a,b,c]) and inventory.configure(40000,50000),"construction fixture")
	check(not site.reinforce(inventory,a) and not site.restore_reinforcements([a]),"missing structure")
	check(inventory.apply({"wood":12,"scrap":10,"stone":5}),"actual resources")
	check(site.build(inventory,c,"gate") and site.build(inventory,b,"wall") and site.build(inventory,a,"barricade"),"three kinds")
	check(site.damage(a,30) and site.set_gate(c,true),"different HP and gate state")
	var revision: int = site.geometry_revision()
	check(site.reinforce(inventory,c) and site.reinforce(inventory,b) and site.reinforce(inventory,a),"reinforce all types")
	check(inventory.snapshot()["counts"] == {"wood":3,"scrap":2,"stone":1},"exact costs")
	check(site.geometry_revision() == revision and site.health_at(a) == 70 and site.gate_is_open(c),"no healing or geometry change")
	check(site.reinforcement_snapshot() == [a,b,c],"canonical ordering")
	check(not site.reinforce(inventory,b) and inventory.snapshot()["counts"] == {"wood":3,"scrap":2,"stone":1},"no duplicate cost")
	check(site.damage(a,10) and site.health_at(a) == 62,"rounded impact")
	check(site.damage(a,1) and site.health_at(a) == 61,"nonzero minimum impact")
	check(site.wear_structure(a,5) and site.health_at(a) == 56 and site.wear_days(1) and site.health_at(a) == 54,"wear is not reduced")
	check(site.repair(inventory,a) and site.health_at(a) == 79,"paid repair unchanged")
	check(site.damage(c,1000) and not site.gate_is_open(c) and site.reinforcement_snapshot() == [a,b],"destruction clears reinforcement")
	check(not site.build(inventory,c,"gate"),"rebuild still costs full materials")
	check(inventory.apply({"wood":1}) and site.build(inventory,c,"gate") and not site.structure_view(c).get("reinforced",false),"rebuild starts unreinforced")
	var saved: Array = site.reinforcement_snapshot()
	check(not site.restore_reinforcements([a,a]) and not site.restore_reinforcements([b,a]) and not site.restore_reinforcements([a,Vector3i(9,9,0)]) and site.reinforcement_snapshot() == saved,"atomic rejection")
	var clone = Construction.new()
	check(clone.configure([a,b,c]) and clone.restore_durability(site.durability_view()) and clone.restore_reinforcements(saved) and clone.reinforcement_snapshot() == saved,"independent restore")
	check(clone.restore_durability(site.durability_view()) and clone.reinforcement_snapshot().is_empty(),"legacy restore clears metadata")

func infected() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var controller = Controller.new()
	var site = Placement.new()
	var supplies = Containers.new()
	var survival = Session.new()
	var bases = Bases.new()
	var cell := Vector3i(10,3,0)
	var origin := Vector2i(336,80)
	var enemy := Vector2i(336,140)
	check(actors.configure([1,1,1,1],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(origin) == 1 and actors.bind_player(1),"infected fixture owner")
	for i in range(2,4):
		check(actors.spawn_at(enemy) == i and actors.expose(i),"infected target")
	check(actors.advance_ticks(4) and actors.sync_active(Vector2i.ZERO) and controller.configure(actors,120,120,12,120),"infected AI")
	check(site.configure(actors) and bases.configure(actors) and supplies.configure(actors,12000,16000),"infected fixture domains")
	check(supplies.seed_container(origin,0,12000,16000,{"wood":4,"scrap":4}) == 1 and supplies.seal() and survival.configure(clock,actors,supplies),"infected fixture supplies")
	check(survival.take(1,"wood",4) and survival.take(1,"scrap",4) and survival.build_shelter(site,cell,"gate") and bases.create_base(Rect2i(10,2,1,2)) == 1,"build gate inside claim")
	check(survival.create_maintenance(bases,site) != null and survival.reinforce_shelter(site,bases,cell) and actors.attach_shelter(site),"reinforced gate")
	check(survival.set_shelter_gate(site,cell,true) and controller.step(6) and controller.resolve_attacks().is_empty(),"observe through open gate")
	check(survival.set_shelter_gate(site,cell,false) and controller.step(6) and controller.resolve_attacks().is_empty(),"actual attacks")
	check(site.structure_view(cell)["hp"] == 134 and actors.actor_view(1)["health"] == 100,"two reinforced actual hits")
	for i in range(9):
		check(actors.advance_ticks(6) and controller.step(6),"infected cycle")
		controller.resolve_attacks()
	check(site.structure_view(cell).is_empty() and site.reinforcement_snapshot().is_empty(),"reinforced barrier fails under repeated attacks")

func _initialize() -> void:
	domain()
	infected()
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	var a := Vector3i(10,3,0)
	var b := Vector3i(11,3,0)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":Clock.TICKS_PER_DAY-1}),"midnight")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors)
	if survival == null:
		check(false,"policy")
		quit(1)
		return
	check(survival.take(2,"wood",4) and survival.take(2,"scrap",2),"loot")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(96,80)) and survival.take(3,"wood",2) and survival.take(3,"stone",4) and survival.take(3,"scrap",2),"reinforcement supply")
	check(walk_to(actors,Vector2i(336,80)) and survival.build_shelter(site,b,"wall") and survival.build_shelter(site,a,"barricade"),"structures")
	check(bases.create_base(Rect2i(10,2,2,2)) == 1,"claim")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival),"attach upkeep")
	if upkeep == null:
		quit(1)
		return
	var pack: Dictionary = survival.status_view()["pack"]
	check(bases.abandon(1) and not survival.reinforce_shelter(site,bases,a) and bases.occupy(1),"abandoned unavailable")
	check(walk_to(actors,Vector2i(400,80)) and not survival.reinforce_shelter(site,bases,b) and walk_to(actors,Vector2i(368,80)),"remote denied")
	clock.set_paused(true)
	check(not survival.reinforce_shelter(site,bases,b),"paused")
	clock.set_paused(false)
	check(survival.status_view()["pack"] == pack and survival.reinforce_shelter(site,bases,b),"paid wall")
	check(walk_to(actors,Vector2i(336,80)) and site.damage_structure(a,40) and survival.reinforce_shelter(site,bases,a),"damaged barricade")
	check(survival.status_view()["pack"]["counts"] == {"wood":1} and site.structure_view(a)["hp"] == 60,"cost and no healing")
	check(not survival.reinforce_shelter(site,bases,a) and not survival.reinforce_shelter(site,bases,Vector3i(10,4,0)),"duplicate and missing")
	check(site.damage_structure(a,20) and site.damage_structure(b,20) and site.structure_view(a)["hp"] == 45 and site.structure_view(b)["hp"] == 185,"reduced impact")
	var player := {"id":1,"position":Vector2(336,80),"zoom":2}
	var old5: Dictionary = PlayCheckpoint.capture(sim,survival,site,player)
	var old6: Dictionary = BaseCheckpoint.capture(sim,survival,site,bases,player)
	var old7: Dictionary = Previous.capture(sim,survival,site,bases,upkeep,player)
	var state: Dictionary = Checkpoint.capture(sim,survival,site,bases,upkeep,player)
	check(not old5.is_empty() and not old6.is_empty() and not old7.is_empty() and state.get("schema") == 8 and state.get("reinforced") == [a,b],"complete schema 8")
	if state.is_empty():
		quit(1)
		return
	check(sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,false,false,false) and site.structure_view(a)["hp"] == 43 and site.structure_view(b)["hp"] == 183,"real daily wear unreduced")
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty(),"restore")
	if restored.is_empty():
		quit(1)
		return
	check(Checkpoint.capture(restored["simulation"],restored["survival"],restored["site"],restored["bases"],restored["maintenance"],player) == state,"exact roundtrip")
	check(restored["site"].damage_structure(a,20) and restored["site"].structure_view(a)["hp"] == 30,"restored impact resistance")
	var bad: Dictionary = state.duplicate(true)
	bad["reinforced"] = [b,a]
	check(Checkpoint.restore(bad).is_empty(),"unsorted")
	bad = state.duplicate(true)
	bad["maintenance_state"]["bases"]["territory"]["bases"][0]["bounds"] = Rect2i(11,2,1,2)
	check(Checkpoint.restore(bad).is_empty(),"outside territory rejected")
	for legacy in [old5,old6,old7]:
		var migrated: Dictionary = Checkpoint.restore(legacy)
		check(not migrated.is_empty() and migrated["site"].reinforcement_snapshot().is_empty(),"legacy starts unreinforced")
	var bytes: PackedByteArray = Codec.encode(state,4)
	check(not bytes.is_empty() and Codec.encode(state,4) == bytes and Codec.decode(bytes,4).get("state") == state,"canonical binary")
	if bytes.is_empty():
		quit(1)
		return
	check(Codec.decode(PlayCodec.encode(old5,1),1).get("state") == old5 and Codec.decode(BaseCodec.encode(old6,2),2).get("state") == old6 and Codec.decode(PreviousCodec.encode(old7,3),3).get("state") == old7,"three legacy codecs")
	check(Codec.encode(old7,3).is_empty() and PreviousCodec.decode(bytes,4)["status"] != "ok","no downgrade")
	var offset: int = Codec.HEADER_SIZE+bytes.decode_s32(16)
	for mode in range(6):
		var body: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
		match mode:
			0: body.encode_s32(20,513)
			1: body.encode_s32(offset,1000)
			2: body.encode_s32(offset+Codec.ROW_SIZE,10)
			3: body.encode_s32(16,2147483647)
			4: body.encode_s32(4,9)
			5: body.encode_s32(12,2)
		body.append_array(Legacy.digest(body))
		check(Codec.decode(body,4)["status"] == ("incompatible" if mode in [4,5] else "corrupt"),"forged field %d" % mode)
	var directory := ProjectSettings.globalize_path("user://oz-reinforce-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var s7 = Store.new(directory,PreviousCodec)
	var s8 = Store.new(directory,Codec)
	check(s7.save(old7).get("generation") == 1 and s8.load_latest().get("state") == old7,"read legacy generation")
	check(s8.save(state).get("generation") == 2 and s8.load_latest().get("state") == state,"append schema 8")
	check(s7.load_latest()["status"] in ["incompatible","limit"] and s7.save(old7)["status"] in ["incompatible","limit"],"old writer refused")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and s8.load_latest().get("state") == old7 and s8.load_latest().get("recovered",false),"recover schema 7")
	check(s8.save(state).get("generation") == 3,"append after recovery")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_REINFORCEMENT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_REINFORCEMENT_PASS")
	quit(0 if failures == 0 else 1)
