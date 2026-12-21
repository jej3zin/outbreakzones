extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/npc_codec.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Rations = preload("res://survival/ration_policy.gd")
const Route = preload("res://shelter/ration_route.gd")
const Placement = preload("res://shelter/placement.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func walk_player(scene: Node,target: Vector2i) -> bool:
	var actors: RefCounted = scene.simulation().registry
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	for i in range(128):
		var origin: Vector2i = actors.actor_view(1)["pixel"]
		if origin == target:
			return true
		var diff := target-origin
		var step := Vector2i(clampi(diff.x,-8,8),0) if diff.x != 0 else Vector2i(0,clampi(diff.y,-8,8))
		if not actors.sync_player_position(origin+step,0):
			return false
		body.position = Vector2(origin+step)
	return false

func critical(state: Dictionary,ids: Array,food: bool,water: bool) -> void:
	for row in state["npc"]["records"]:
		if row["id"] in ids:
			row["hunger"] = P.LIMIT if food else 0
			row["thirst"] = P.LIMIT if water else 0
			row["intent"] = Priority.Intent.WATER if water else Priority.Intent.FOOD

func run_ticks(scene: Node,count: int) -> void:
	for i in range(count):
		scene._physics_process(0.0)

func source_count(survival: RefCounted,id: int,item: String) -> int:
	for row in survival.snapshot()["supplies"]["containers"]:
		if row["id"] == id:
			return row["inventory"]["counts"].get(item,0)
	return -1

func _run() -> void:
	# The reserve is category-based, not a reserve of every food species.
	check(not Rations.can_take({"counts":{"water":1}},"water"),"water reserve")
	check(not Rations.can_take({"counts":{"food_carrot":1}},"food_carrot"),"food reserve")
	check(Rations.can_take({"counts":{"food_carrot":1,"food":1}},"food_carrot"),"aggregate food surplus")
	check(Rations.select({"counts":{"food_fresh":1,"food":1},"freshness":{"food_fresh":[1,0]}},"food") == "food_fresh","oldest lot before ordinary food")
	check(not Rations.can_take({"counts":{"wood":30}},"wood"),"non-ration denied")
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"Shelter")
	var sim: RefCounted = scene.simulation()
	var survival: RefCounted = scene.get("_survival")
	var bases: RefCounted = scene.get("_bases")
	var upkeep: RefCounted = scene.get("_maintenance")
	var farm: RefCounted = scene.get("_agriculture")
	check(survival.take(1,"water",2) and survival.take(1,"food",2),"real cache withdrawals")
	check(walk_player(scene,Vector2i(96,32)) and bases.create_base(Rect2i(2,0,7,4)) == 1,"base excludes original stash")
	check(survival.transfer_base_stock(1,"water",2,true) and survival.transfer_base_stock(1,"food",2,true),"base two of each")
	var board: RefCounted = farm.planting_orders()
	check(board.enroll(1,6) and board.enroll(1,7),"two idle residents")
	var fixture: Dictionary = scene.capture_play_state()
	critical(fixture,[6,7],true,true)
	check(scene.restore_play_state(fixture),"critical fixture")
	body.set_physics_process(false)
	sim = scene.simulation()
	upkeep = scene.get("_maintenance")
	survival = scene.get("_survival")
	var point: Vector2i = upkeep.ration_point(1)["pixel"]
	var origin: Vector2i = sim.registry.actor_view(6)["pixel"]
	var before: Dictionary = upkeep.stock_view(1)
	check(not sim.registry.can_sense(origin,0,point,0,Route.ACCESS),"starts outside access")
	check(not upkeep.consume_worker_ration(1,6,"water") and upkeep.stock_view(1) == before,"remote debit rejected")
	var initial_pack: Dictionary = survival.status_view()["pack"]
	run_ticks(scene,6)
	var next: Vector2i = sim.registry.actor_view(6)["pixel"]
	check(next != origin and (next-origin).length() <= 8 and scene.get("_shelter").can_step(origin,next-origin,0),"one physical legal step")
	check(upkeep.stock_view(1) == before,"no debit while travelling")
	var mid: Dictionary = scene.capture_play_state()
	var raw := Codec.encode(mid,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state") == mid,"mid-route persisted")
	run_ticks(scene,90)
	var after: Dictionary = scene.capture_play_state()
	check(upkeep.stock_view(1)["counts"] == {"food":1,"water":1},"two residents compete; reserve survives")
	check(survival.status_view()["pack"] == initial_pack,"no player pack access")
	var relieved_water := 0
	var relieved_food := 0
	for id in [6,7]:
		var values: Vector4i = sim.npc_needs_view(id)["values"]
		if values.y < P.LIMIT:
			relieved_water += 1
		if values.x < P.LIMIT:
			relieved_food += 1
	check(relieved_water == 1 and relieved_food == 1,"only one actual ration per category")
	check(scene.restore_play_state(mid),"load while travelling")
	body.set_physics_process(false)
	run_ticks(scene,90)
	check(scene.capture_play_state() == after,"exact replay after mid-route load")
	# Player moves one of the reserves back to the visible cache, making two
	# units there. The NPC now needs to travel outside its own claim.
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	check(survival.transfer_base_stock(1,"water",1,false),"player may withdraw reserve")
	check(walk_player(scene,Vector2i(32,32)) and survival.deposit(1,"water",1),"external cache has surplus")
	board = scene.get("_agriculture").planting_orders()
	check(board.leave(7),"one resident remains")
	var cache_fixture: Dictionary = scene.capture_play_state()
	critical(cache_fixture,[6],false,true)
	check(scene.restore_play_state(cache_fixture),"external cache fixture")
	body.set_physics_process(false)
	sim = scene.simulation()
	upkeep = scene.get("_maintenance")
	survival = scene.get("_survival")
	bases = scene.get("_bases")
	var targets: Array = upkeep.ration_sources(1,6,"water")
	check(targets.size() == 1 and targets[0]["source"] == 1,"visible unclaimed external stash selected")
	check(not upkeep.consume_worker_cache(1,6,1,"water"),"remote cache debit rejected")
	# Claim the cache as a different base: neither navigation nor payment
	# may steal it, even after abandonment.
	check(bases.create_base(Rect2i(0,0,2,2)) == 2,"other owner claim")
	check(upkeep.ration_sources(1,6,"water").is_empty() and not upkeep.consume_worker_cache(1,6,1,"water"),"other claim protected")
	check(bases.abandon(2) and upkeep.ration_sources(1,6,"water").is_empty(),"abandoned other claim protected")
	check(scene.restore_play_state(cache_fixture),"restore unclaimed cache")
	body.set_physics_process(false)
	sim = scene.simulation()
	upkeep = scene.get("_maintenance")
	survival = scene.get("_survival")
	var pack: Dictionary = survival.status_view()["pack"]
	var start: Vector2i = sim.registry.actor_view(6)["pixel"]
	var moved_safely := true
	var outside := false
	for i in range(36):
		var old: Vector2i = sim.registry.actor_view(6)["pixel"]
		run_ticks(scene,6)
		var at: Vector2i = sim.registry.actor_view(6)["pixel"]
		if at != old and ((at-old).length() > 8 or not scene.get("_shelter").can_step(old,at-old,0)):
			moved_safely = false
		if not scene.get("_bases").base_view(1)["bounds"].has_point(Vector2i(Route.cell(at).x,Route.cell(at).y)):
			outside = true
		if sim.npc_needs_view(6)["values"].y < P.LIMIT:
			break
	check(moved_safely and outside and sim.registry.actor_view(6)["pixel"] != start,"physically walked outside claim")
	check(sim.npc_needs_view(6)["values"].y == P.LIMIT-36000,"external cache water relief")
	check(source_count(survival,1,"water") == 1,"external reserve remains")
	check(survival.status_view()["pack"] == pack,"external search never touches pack")
	check(not upkeep.consume_worker_cache(1,6,1,"water"),"last cache unit cannot be consumed")
	run_ticks(scene,90)
	check(scene.get("_bases").worker_inside(1,6),"returns physically to own base")
	check(source_count(survival,1,"water") == 1,"return does not spend protected reserve")
	# Actual Shelter geometry (paid wall and gate): opening/closing changes
	# the stateless route immediately, without a stale path or teleport.
	check(walk_player(scene,Vector2i(96,80)) and survival.take(3,"wood",6) and survival.take(3,"stone",2) and survival.take(3,"scrap",2),"real obstruction materials")
	check(walk_player(scene,Vector2i(336,112)) and scene.get("_bases").create_base(Rect2i(10,3,4,2)) == 2,"separate route fixture")
	var site: RefCounted = scene.get("_shelter")
	var gate := Vector3i(11,4,0)
	check(survival.build_shelter(site,Vector3i(11,3,0),"wall") and walk_player(scene,Vector2i(336,144)) and survival.build_shelter(site,gate,"gate"),"paid wall and closed gate")
	var blocked_origin := Vector2i(392,144)
	var target := Vector2i(336,144)
	var closed: Dictionary = Route.next_step(site,scene.get("_bases"),2,Rect2i(10,3,4,2),blocked_origin,target,true)
	check(not site.can_step(blocked_origin,Vector2i(-8,0),0) and (closed.is_empty() or (closed.get("status") == "walking" and site.can_step(blocked_origin,closed["delta"],0))),"closed gate never crossed")
	check(survival.set_shelter_gate(site,gate,true),"open gate physically")
	var opened: Dictionary = Route.next_step(site,scene.get("_bases"),2,Rect2i(10,3,4,2),blocked_origin,target,true)
	check(opened.get("status") == "walking" and opened.get("delta") == Vector2i(-8,0),"open gate direct legal route")
	check(survival.set_shelter_gate(site,gate,false) and not site.can_step(blocked_origin,opened.get("delta",Vector2i.ZERO),0),"closing invalidates route immediately")
	scene.queue_free()
	await process_frame
	print("C02C NPC FORAGING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
