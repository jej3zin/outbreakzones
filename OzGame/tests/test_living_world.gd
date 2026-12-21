extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://living/living_codec.gd")
const Previous = preload("res://shelter/expedition_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Session = preload("res://survival/session.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Placement = preload("res://shelter/placement.gd")
var checks := 0
var fails := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func freeze(scene: Node) -> void:
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	for i in range(512):
		var origin: Vector2i = actors.actor_view(1)["pixel"]
		if origin == target:
			return true
		var diff := target-origin
		var step := Vector2i(clampi(diff.x,-8,8),0) if diff.x != 0 else Vector2i(0,clampi(diff.y,-8,8))
		if not actors.sync_player_position(origin+step,0):
			return false
	return false

func coarse_ticks(sim: RefCounted,survival: RefCounted,center: Vector2i,count: int) -> bool:
	for i in range(count):
		if not sim.tick_survival(center,survival,Session.Activity.REST,true,false,false):
			return false
	return true

func test_farming(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var farm: RefCounted = scene.get("_agriculture")
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var actor: RefCounted = sim.registry
	var cell := Vector3i(29,19,0)
	check(farm.auto_cell_count(2) == 1 and farm.plot_view(cell).is_empty(),"new eastern farm plan, no free planted crop")
	check(walk_to(actor,Vector2i(48,48)) and walk_to(actor,Vector2i(-2000,48)) and walk_to(actor,Vector2i(-2000,-2000)),"player travels away on roads")
	scene.get_node("Actors/Player").position = Vector2(actor.actor_view(1)["pixel"])
	check(actor.sync_active(Vector2i(-4,-4)) and actor.outside_active_region(15),"farm is genuinely outside streaming")
	var jobs: Array = farm.auto_jobs(2,15,{},true)
	check(jobs.size() == 1 and jobs[0]["kind"] == Farm.AutoJob.PLANT,"remote authorized planting")
	if jobs.is_empty():
		return
	var before: Dictionary = upkeep.stock_view(2)
	check(not farm.commit_auto_job(2,15,jobs[0]) and upkeep.stock_view(2) == before,"physical action rejected outside streaming")
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"remote planting scheduler")
	var after: Dictionary = upkeep.stock_view(2)["counts"]
	check(not farm.plot_view(cell).is_empty() and after["seed"] == before["counts"]["seed"]-1 and after["water"] == before["counts"]["water"]-1,"one seed and water paid for one real crop")
	check(not farm.commit_auto_job(2,15,jobs[0],true),"stale planting cannot spend twice")
	var checkpoint: Dictionary = scene.capture_play_state()
	var raw := Codec.encode(checkpoint,2)
	check(not raw.is_empty() and Codec.decode(raw,2).get("state") == checkpoint,"offscreen crop saved in same farm authority")
	# Controlled test fixture for future day states; the existing farm suite
	# separately verifies natural day growth, weather and maturity.
	farm._plots[cell]["moisture"] = 0
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60) and farm.plot_view(cell)["moisture"] == 2 and upkeep.stock_view(2)["counts"]["water"] == after["water"]-1,"one paid remote watering")
	farm._plots[cell]["growth"] = Crops.definition("seed")["maturity"]
	var supply: Dictionary = upkeep.stock_view(2)["counts"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"remote harvest scheduler")
	var harvest: Dictionary = upkeep.stock_view(2)["counts"]
	check(farm.plot_view(cell).is_empty() and harvest["food_fresh"] == Crops.definition("seed")["food"] and harvest["seed"] == supply["seed"]+Crops.definition("seed")["seeds"],"one mature harvest, real yield, no same-interval replant")
	check(actor.sync_active(Vector2i(1,1)) and farm.auto_jobs(2,15,{},true).is_empty(),"reactivation disables coarse farming")
	var local_jobs: Array = farm.auto_jobs(2,15,{})
	check(local_jobs.size() == 1 and not farm.commit_auto_job(2,15,local_jobs[0],true) and farm.commit_auto_job(2,15,local_jobs[0]),"only local path may plant after reactivation")
	check(upkeep.stock_view(2)["counts"]["seed"] == harvest["seed"]-1 and upkeep.stock_view(2)["counts"]["water"] == harvest["water"]-1,"identical planted recipe after handoff")
	check(scene.restore_play_state(checkpoint),"resume crop from checkpoint")
	freeze(scene)
	check(scene.capture_play_state() == checkpoint,"exact offscreen crop reload")

func total_material(scene: Node,item: String) -> int:
	var upkeep: RefCounted = scene.get("_maintenance")
	var total := 0
	for row in scene.get("_survival").snapshot()["supplies"]["containers"]:
		total += int(row["inventory"]["counts"].get(item,0))
	for base in [1,2]:
		total += int(upkeep.stock_view(base)["counts"].get(item,0))
	for row in upkeep.supply_checkpoint()["cargo"]:
		total += int(row["item"] == item)
	return total

func test_remote_work(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var site: RefCounted = scene.get("_shelter")
	var damaged := Vector3i(27,20,0)
	# Remove outbreak hazards in this controlled economy fixture, without
	# granting inventory, altering a claim, or constructing a free crop.
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	check(site.structure_view(damaged).get("hp",0) == 50,"finite damaged scenario barricade")
	check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(-2000,-2000)),"travel outside both work regions")
	scene.get_node("Actors/Player").position = Vector2(actors.actor_view(1)["pixel"])
	check(actors.sync_active(Vector2i(-4,-4)) and actors.outside_active_region(13) and actors.outside_active_region(10),"both communities remote")
	check(not upkeep.commit_worker_repair(2,damaged,13),"local repair cannot execute remote")
	var initial_wood: int = upkeep.stock_view(2)["counts"]["wood"]
	var initial_bandages := total_material(scene,"bandage")
	var initial_stone := total_material(scene,"stone")
	var origin: Vector2i = actors.actor_view(10)["pixel"]
	var initial_pack: Dictionary = survival.status_view()["pack"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"first coarse repair/logistics interval")
	check(site.structure_view(damaged)["hp"] == 75 and upkeep.stock_view(2)["counts"]["wood"] == initial_wood-1,"one real repair, one wood and one cell reservation")
	var next: Vector2i = actors.actor_view(10)["pixel"]
	check(next != origin and (next-origin).length_squared() <= 64 and site.can_step(origin,next-origin,0),"remote route makes one legal step")
	var needs: Vector4i = sim.npc_needs_view(10)["values"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),6) and sim.npc_needs_view(10)["values"] == P.advance(needs.x,needs.y,needs.z,needs.w,6,P.Activity.WALK),"remote step uses same walking physiology")
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),54),"next coarse interval")
	check(site.structure_view(damaged)["hp"] == 100 and upkeep.stock_view(2)["counts"]["wood"] == initial_wood-2 and not upkeep.commit_worker_repair(2,damaged,13,true),"full repair has no further debit")
	var carried := {}
	var carrier := 0
	var steps_ok := true
	for interval in range(30):
		if not coarse_ticks(sim,survival,Vector2i(-4,-4),60):
			steps_ok = false
			break
		for id in [10,11,12]:
			if not upkeep.supply_cargo(id).is_empty():
				carrier = id
				carried = upkeep.supply_cargo(id)
				break
		if carrier != 0:
			break
	check(steps_ok and carrier != 0,"coarse worker physically picks up a finite cache")
	if carrier == 0:
		return
	check(not scene.get("_bases").worker_inside(1,carrier) and not upkeep.commit_supply_deposit(1,carrier,true),"no deposit from outside home")
	check(total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone,"cache plus cargo plus stock conserved")
	check(upkeep.supply_sources(1,carrier,{},true).is_empty() and not upkeep.commit_supply_deposit(1,carrier),"single cargo, physical path denied")
	var saved: Dictionary = scene.capture_play_state()
	var bytes := Codec.encode(saved,3)
	check(not bytes.is_empty() and Codec.decode(bytes,3).get("state") == saved,"remote cargo saved by existing schema")
	var delivery := false
	var stock_before: int = upkeep.stock_view(1)["counts"].get(carried["item"],0)
	var intervals := 0
	for interval in range(30):
		intervals += 1
		if not coarse_ticks(sim,survival,Vector2i(-4,-4),60):
			break
		if upkeep.supply_cargo(carrier).is_empty():
			delivery = true
			break
	check(delivery and upkeep.stock_view(1)["counts"].get(carried["item"],0) > stock_before,"physical return deposits exactly existing cargo")
	check(total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone and survival.status_view()["pack"] == initial_pack,"delivery conserves material and player pack")
	var delivered: Dictionary = scene.capture_play_state()
	check(scene.restore_play_state(saved),"restore in-flight remote shipment")
	freeze(scene)
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	actors = sim.registry
	check(scene.capture_play_state() == saved and coarse_ticks(sim,survival,Vector2i(-4,-4),60*intervals) and scene.capture_play_state() == delivered,"deterministic delivery after reload")
	check(scene.restore_play_state(saved),"restore for streaming handoff")
	freeze(scene)
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	actors = sim.registry
	check(walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(48,48)),"actual player re-enters region")
	scene.get_node("Actors/Player").position = Vector2(actors.actor_view(1)["pixel"])
	check(actors.sync_active(Vector2i.ZERO) and not upkeep.commit_supply_deposit(1,carrier,true) and upkeep.supply_deposit_target(1,carrier,true).is_empty(),"remote cargo path disabled on activation")
	var local_delivered := false
	for interval in range(120):
		if not coarse_ticks(sim,survival,Vector2i.ZERO,6):
			break
		if upkeep.supply_cargo(carrier).is_empty():
			local_delivered = true
			break
	check(local_delivered and total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone,"one shared cargo delivered locally after handoff")

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	freeze(scene)
	if not scene.get("_living_world"):
		push_error("Run with --oz-outbreak --oz-shelter --oz-living-world")
		quit(1)
		return
	var sim: RefCounted = scene.simulation()
	var bases: RefCounted = scene.get("_bases")
	var farm: RefCounted = scene.get("_agriculture")
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var board: RefCounted = farm.planting_orders()
	check(bases.independent_ids() == [1,2] and bases.active_id() == 0,"two independent claims, no player claim")
	check(sim.registry.count() == 15 and board.members_at(1) == [10,11,12] and board.members_at(2) == [13,14,15],"six unique persistent residents")
	var initial: Dictionary = upkeep.stock_view(1)
	check(initial["counts"] == {"water":12,"food":12,"wood":4,"seed":3},"bounded initial endowment")
	check(not upkeep.initialize_independent(1) and upkeep.stock_view(1) == initial,"no duplicate endowment")
	check(not board.enroll_independent(2,10),"no duplicate member")
	check(not bases.occupy(1) and not bases.abandon(1) and not bases.expand_community(1),"no player claim authority")
	var start: Dictionary = scene.capture_play_state()
	check(start.get("schema") == Codec.SCHEMA,"separate schema")
	var raw := Codec.encode(start,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state") == start,"exact binary roundtrip")
	check(Previous.decode(raw,1).get("status") == "incompatible" and Codec.decode(Previous.encode(start["world"],1),1).get("status") == "incompatible","bidirectional save isolation")
	if raw.size() > 20:
		var corrupt := raw.duplicate()
		corrupt[16] ^= 1
		check(Codec.decode(corrupt,1).get("status") == "corrupt","wrong digest")
	for kind in ["duplicate","missing_actor","player_owner","wrong_member","wrong_base","omitted_claim","changed_founder"]:
		var bad := start.duplicate(true)
		match kind:
			"duplicate": bad["independent"].append(bad["independent"][0].duplicate())
			"missing_actor": bad["independent"][0]["founder"] = 999
			"player_owner": bad["independent"][0]["founder"] = 1
			"wrong_member": bad["independent"][0]["founder"] = 2
			"wrong_base": bad["independent"][0]["base"] = 999
			"omitted_claim": bad["independent"].pop_back()
			"changed_founder": bad["independent"][0]["founder"] = 11
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state() == start,"atomic invalid "+kind)
	var store := Store.new(Codec.DIRECTORY,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == start,"F5 independent profile")
	scene._handle_save_action("load")
	freeze(scene)
	check(scene.capture_play_state() == start,"F9 preserves exact identity and stock")
	sim = scene.simulation()
	bases = scene.get("_bases")
	upkeep = scene.get("_maintenance")
	survival = scene.get("_survival")
	farm = scene.get("_agriculture")
	board = farm.planting_orders()
	check(not upkeep.initialize_independent(1),"no endowment after reload")
	# Simulate a streaming handoff without moving the real player or rewriting
	# any worker identity. Only the coarse ration path is eligible offscreen.
	check(sim.registry.sync_active(Vector2i(3,3)) and sim.registry.outside_active_region(10),"remote handoff")
	check(not sim.registry.outside_active_region(13),"nearby community stays physical")
	# Use the real scheduler and shared clock/physiology throughout.
	var tick_ok := true
	for i in range(6):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok,"sample generated")
	var npc: Dictionary = sim.npc_needs_checkpoint()
	for row in npc["records"]:
		if row["id"] in [10,11,12]:
			row["thirst"] = P.LIMIT
			row["intent"] = Priority.Intent.WATER
	check(sim.restore_npc_needs(npc),"critical thirst fixture")
	var before_pack: Dictionary = survival.status_view()["pack"]
	var before_actor: Dictionary = sim.registry.actor_view(10)
	check(upkeep.remote_ration(1,10,"water") == "water" and upkeep.remote_ration(2,13,"water").is_empty(),"remote versus active ration gate")
	check(not upkeep.consume_worker_ration(1,10,"water"),"physical debit denied remotely")
	tick_ok = true
	for i in range(54):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok,"remote settlement through real scheduler")
	var east_cost := 0 if farm.plot_view(Vector3i(29,19,0)).is_empty() else 1
	check(upkeep.stock_view(1)["counts"]["water"] == 9 and upkeep.stock_view(2)["counts"]["water"] == 12-east_cost,"three paid rations in only remote community; east pays only its own farm")
	check(sim.npc_needs_view(10)["values"].y < P.LIMIT and sim.registry.actor_view(10) == before_actor,"physiology relieved, no teleport or duplicate actor")
	check(survival.status_view()["pack"] == before_pack,"player pack untouched")
	tick_ok = true
	for i in range(60):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok and upkeep.stock_view(1)["counts"]["water"] == 9,"no repeated critical debit")
	check(sim.registry.sync_active(Vector2i(0,0)) and upkeep.remote_ration(1,10,"water").is_empty(),"reactivation ends coarse work")
	# Authorization must also hold when player is standing on the claim.
	check(walk_to(sim.registry,Vector2i(48,48)) and walk_to(sim.registry,Vector2i(176,48)),"physical sample on claim")
	check(not bases.can_access_stock(1) and not upkeep.transfer(1,"water",1,false),"no theft via stock transfer")
	check(not bases.occupy(1) and not bases.abandon(1),"no takeover inside claim")
	var party: RefCounted = scene.get("_escort")
	party.contact = 10
	check(party.in_reach(sim.registry,10) and not party.command(KEY_1,sim.registry,bases,scene.get("_agriculture")) and party.members.is_empty(),"resident refuses recruitment")
	check(not survival.build_shelter(scene.get("_shelter"),Vector3i(5,2,0),"wall"),"no player building in foreign claim")
	check(not bases.player_may_modify(Vector3i(5,2,0)) and not bases.player_may_modify(Vector3i(5,2,1)),"property edit denied")
	check(bases.create_base(Rect2i(4,1,3,3)) == 0,"overlap denied")
	scene.queue_free()
	await process_frame
	var farming_scene = Preview.instantiate()
	root.add_child(farming_scene)
	freeze(farming_scene)
	test_farming(farming_scene)
	farming_scene.queue_free()
	await process_frame
	var work_scene = Preview.instantiate()
	root.add_child(work_scene)
	freeze(work_scene)
	test_remote_work(work_scene)
	work_scene.queue_free()
	await process_frame
	print("OZ_LIVING_WORLD_CHECKS ",checks," FAIL ",fails)
	if fails == 0:
		print("OZ_LIVING_WORLD_PASS")
	quit(0 if fails == 0 else 1)
