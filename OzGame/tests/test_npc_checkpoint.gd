extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/npc_codec.gd")
const Previous = preload("res://shelter/group_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Civil = preload("res://shelter/companion.gd")
const Needs = preload("res://survival/npc_needs.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func row_for(state: Dictionary,id: int) -> Dictionary:
	for row in state["npc"]["records"]:
		if row["id"] == id:
			return row
	return {}

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"Shelter start")
	var sim: RefCounted = scene.simulation()
	var bases: RefCounted = scene.get("_bases")
	var survival: RefCounted = scene.get("_survival")
	var farm: RefCounted = scene.get("_agriculture")
	var upkeep: RefCounted = scene.get("_maintenance")
	check(bases.create_base(Rect2i(0,0,11,4)) == 1,"claimed shared base")
	check(survival.take(1,"water",3) and survival.take(1,"food",3),"real supplies")
	check(survival.transfer_base_stock(1,"water",2,true) and survival.transfer_base_stock(1,"food",2,true),"deposit exact stock")
	var board: RefCounted = farm.planting_orders()
	check(board.enroll(1,6) and board.enroll(1,7),"two enrolled")
	# R3 requires physical access to the stock point. This fixture starts
	# within reach so the earlier R2 transaction/serialization checks stand.
	var point: Dictionary = upkeep.ration_point(1)
	var arrived := false
	for i in range(80):
		var route: Dictionary = upkeep.ration_route(1,6,{"source":0,"pixel":point["pixel"]})
		if route.get("status") == "access":
			arrived = true
			break
		if route.get("status") != "walking" or not sim.registry.move_step(6,route["delta"]):
			break
	check(arrived,"worker physically reaches stock point")
	var civil := Civil.new()
	civil.set_order(7,Civil.Mode.WAIT)
	scene.get("_escort").add(civil)
	var fixture: Dictionary = scene.capture_play_state()
	check(fixture.get("schema") == Codec.SCHEMA and fixture["world"]["schema"] == 18,"schema 20 wraps order")
	for id in [6,7,8]:
		var row: Dictionary = row_for(fixture,id)
		row["hunger"] = P.LIMIT
		row["thirst"] = P.LIMIT
		row["intent"] = Priority.Intent.WATER
	check(scene.restore_play_state(fixture),"restore critical needs")
	body.set_physics_process(false)
	var saved: Dictionary = scene.capture_play_state()
	check(saved == fixture,"exact capture after restore")
	var raw := Codec.encode(saved,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state") == saved,"binary roundtrip")
	check(Previous.decode(raw,1).get("status") == "incompatible","old codec rejects schema 20")
	var bad_raw := raw.duplicate()
	bad_raw[12] ^= 1
	check(Codec.decode(bad_raw,1).get("status") == "corrupt","digest tamper")
	var bad_body := raw.slice(0,raw.size()-Codec.DIGEST_SIZE)
	bad_body.encode_s32(16,257)
	bad_body.append_array(Legacy.digest(bad_body))
	check(Codec.decode(bad_body,1).get("status") == "corrupt","oversized count even with recomputed hash")
	for mutation in ["player","duplicate","missing","future","invalid_meter","invalid_intent","invalid_active","invalid_sample","bad_floor","bad_marker"]:
		var bad: Dictionary = saved.duplicate(true)
		var row: Dictionary = bad["npc"]["records"][0]
		match mutation:
			"player": row["id"] = 1
			"duplicate": bad["npc"]["records"][1]["id"] = row["id"]
			"missing": bad["npc"]["records"].pop_back()
			"future": bad["npc"]["tick"] += 100
			"invalid_meter": row["thirst"] = P.LIMIT+1
			"invalid_intent": row["intent"] = 99
			"invalid_active": row["active"] = 1
			"invalid_sample": row["pixel"] = Vector2i(100000,100000)
			"bad_floor": row["floor"] = 2
			"bad_marker": row["tick"] = -1
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state() == saved,"atomic rejection "+mutation)
	var dir := ProjectSettings.globalize_path("user://oz-npc-checkpoint-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store := Store.new(dir,Codec)
	var previous_store := Store.new(dir,Previous)
	check(previous_store.save(saved["world"]).get("generation") == 1,"write actual old generation")
	scene.set("_outbreak_store",store)
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.simulation().npc_needs_view(6)["values"] == Vector4i(0,0,P.LIMIT,P.LIMIT),"legacy deterministic initialization")
	check(scene.restore_play_state(saved),"restore original fixture")
	body.set_physics_process(false)
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == saved and store.load_latest().get("generation") == 2,"new immutable generation F5")
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	var pack: Dictionary = survival.status_view()["pack"]
	for i in range(6):
		scene._physics_process(0.0)
	check(upkeep.stock_view(1)["counts"] == {"food":2,"water":1},"one real water debit, no other worker took stock")
	check(sim.npc_needs_view(6)["values"].y == P.LIMIT-36000,"shared water relief")
	check(sim.npc_needs_view(7)["values"].y == P.LIMIT and sim.npc_needs_view(8)["values"].y == P.LIMIT,"escort and outsider untouched")
	check(survival.status_view()["pack"] == pack,"player pack untouched")
	for i in range(6):
		scene._physics_process(0.0)
	check(upkeep.stock_view(1)["counts"] == {"food":1,"water":1},"one food debit")
	check(sim.npc_needs_view(6)["values"].x == P.LIMIT-27000,"shared food relief")
	var after: Dictionary = scene.capture_play_state()
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved,"F9 restores exact physiology and stock")
	for i in range(12):
		scene._physics_process(0.0)
	check(scene.capture_play_state() == after,"deterministic continuation including payments")
	# Empty stock is not permission to use the player's pack.
	survival = scene.get("_survival")
	check(survival.transfer_base_stock(1,"water",1,false) and survival.transfer_base_stock(1,"food",1,false),"remove remaining rations")
	var empty_stock: Dictionary = scene.capture_play_state()
	var critical: Dictionary = row_for(empty_stock,6)
	critical["hunger"] = P.LIMIT
	critical["thirst"] = P.LIMIT
	check(scene.restore_play_state(empty_stock),"empty stock critical fixture")
	body.set_physics_process(false)
	var empty_pack: Dictionary = scene.get("_survival").status_view()["pack"]
	for i in range(6):
		scene._physics_process(0.0)
	check(scene.simulation().npc_needs_view(6)["values"].x == P.LIMIT and scene.simulation().npc_needs_view(6)["values"].y == P.LIMIT and scene.get("_survival").status_view()["pack"] == empty_pack,"no ration means no relief or pack theft")
	check(scene.restore_play_state(after),"restore after ration scenario")
	body.set_physics_process(false)
	# Preserve direct orders and threat safety while rations are available.
	survival = scene.get("_survival")
	check(survival.transfer_base_stock(1,"water",1,true),"restore available surplus for safety checks")
	var urgent: Dictionary = scene.capture_play_state()
	row_for(urgent,6)["thirst"] = P.LIMIT
	check(scene.restore_play_state(urgent),"urgent fixture")
	body.set_physics_process(false)
	sim = scene.simulation()
	upkeep = scene.get("_maintenance")
	var remaining: Dictionary = upkeep.stock_view(1)
	check(sim.registry.set_threat(6,true),"simulated threat")
	sim._npc_ration_cycle()
	check(upkeep.stock_view(1) == remaining and sim.npc_needs_view(6)["values"].y == P.LIMIT,"threat blocks consumption")
	check(sim.registry.set_threat(6,false),"clear threat")
	board = scene.get("_agriculture").planting_orders()
	var assigned := false
	for x in range(3,11):
		if not board.assign(1,1,6,Vector3i(x,3,0),"seed").is_empty():
			assigned = true
			break
	check(assigned and board.busy(6),"valid delegated planting order")
	sim._npc_ration_cycle()
	check(upkeep.stock_view(1) == remaining and sim.npc_needs_view(6)["values"].y == P.LIMIT,"busy worker keeps order and stock")
	check(scene.restore_play_state(after),"return to original continuation")
	body.set_physics_process(false)
	sim = scene.simulation()
	var id: int = sim.registry.spawn_at(Vector2i(408,80))
	var newborn: Dictionary = scene.capture_play_state()
	check(id > 0 and row_for(newborn,id).get("tick") == -1 and Codec.decode(Codec.encode(newborn,3),3).get("state") == newborn,"unsampled actor exact roundtrip")
	check(scene.restore_play_state(newborn) and scene.simulation().npc_needs_view(id).is_empty(),"unsampled remains unsampled")
	body.set_physics_process(false)
	for i in range(6):
		scene._physics_process(0.0)
	check(not scene.simulation().npc_needs_view(id).is_empty(),"newcomer sampled normally")
	check(scene.simulation().registry.mark_dead(8) and row_for(scene.capture_play_state(),8).is_empty(),"dead filtered between cycles")
	var store_dir := DirAccess.open(dir)
	if store_dir != null:
		for f in store_dir.get_files():
			store_dir.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	print("C02C NPC CHECKPOINT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
