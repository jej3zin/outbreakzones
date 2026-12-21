extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://living/living_codec.gd")
const Previous = preload("res://shelter/expedition_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Session = preload("res://survival/session.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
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
	board = scene.get("_agriculture").planting_orders()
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
	check(upkeep.stock_view(1)["counts"]["water"] == 9 and upkeep.stock_view(2)["counts"]["water"] == 12,"three paid rations in only remote community")
	check(sim.npc_needs_view(10)["values"].y < P.LIMIT and sim.registry.actor_view(10) == before_actor,"physiology relieved, no teleport or duplicate actor")
	check(survival.status_view()["pack"] == before_pack,"player pack untouched")
	tick_ok = true
	for i in range(60):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok and upkeep.stock_view(1)["counts"]["water"] == 9,"no repeated critical debit")
	check(sim.registry.sync_active(Vector2i(-2,-2)) and upkeep.remote_ration(1,10,"water").is_empty(),"reactivation ends coarse work")
	# Authorization must also hold when player is standing on the claim.
	check(walk_to(sim.registry,Vector2i(48,48)) and walk_to(sim.registry,Vector2i(-976,48)) and walk_to(sim.registry,Vector2i(-976,-976)),"physical sample on claim")
	check(not bases.can_access_stock(1) and not upkeep.transfer(1,"water",1,false),"no theft via stock transfer")
	check(not bases.occupy(1) and not bases.abandon(1),"no takeover inside claim")
	var party: RefCounted = scene.get("_escort")
	party.contact = 10
	check(party.in_reach(sim.registry,10) and not party.command(KEY_1,sim.registry,bases,scene.get("_agriculture")) and party.members.is_empty(),"resident refuses recruitment")
	check(not survival.build_shelter(scene.get("_shelter"),Vector3i(-31,-31,0),"wall"),"no player building in foreign claim")
	check(not bases.player_may_modify(Vector3i(-31,-31,0)) and not bases.player_may_modify(Vector3i(-31,-31,1)),"property edit denied")
	check(bases.create_base(Rect2i(-32,-32,3,3)) == 0,"overlap denied")
	scene.queue_free()
	await process_frame
	print("OZ_LIVING_WORLD_CHECKS ",checks," FAIL ",fails)
	if fails == 0:
		print("OZ_LIVING_WORLD_PASS")
	quit(0 if fails == 0 else 1)
