extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/auto_supply_codec.gd")
const Previous = preload("res://shelter/auto_repair_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Civil = preload("res://shelter/companion.gd")
const SITE := Vector3i(2,2,0)
const WATER_SOURCE := 1
var checks := 0
var failures := 0
var worker := 0
var stranger := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func ticks(scene: Node,n: int) -> void:
	for i in range(n):
		scene._physics_process(0.0)

func walk_player(scene: Node,target: Vector2i) -> bool:
	var actors: RefCounted = scene.simulation().registry
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	for i in range(256):
		var origin: Vector2i = actors.actor_view(1)["pixel"]
		if origin==target:
			return true
		var diff := target-origin
		var step := Vector2i(clampi(diff.x,-8,8),0) if diff.x!=0 else Vector2i(0,clampi(diff.y,-8,8))
		if not actors.sync_player_position(origin+step,0):
			return false
		body.position=Vector2(origin+step)
	return false

func fixture() -> Node:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var clock: RefCounted = scene.simulation().clock
	check(clock.restore({"schema":1,"day_index":10,"tick_of_day":clock.tick_of_day()}),"dated fixture")
	check(scene._enable_shelter(),"enable shelter")
	var actors: RefCounted = scene.simulation().registry
	for id in range(2,10):
		actors.mark_dead(id)
	check(walk_player(scene,Vector2i(80,80)),"player at base")
	check(scene.get("_bases").create_base(Rect2i(2,1,3,4))==1,"claim with water cache outside")
	worker=actors.spawn_at(Vector2i(80,64))
	stranger=actors.spawn_at(Vector2i(40,48))
	check(worker>0 and stranger>0 and scene.get("_agriculture").planting_orders().enroll(1,worker),"resident and stranger")
	ticks(scene,6)
	return scene

func stock(scene: Node,item: String="water") -> int:
	return scene.get("_maintenance").stock_view(1)["counts"].get(item,0)

func source(scene: Node,id: int=WATER_SOURCE,item: String="water") -> int:
	for row in scene.get("_maintenance")._supplies.snapshot()["containers"]:
		if row["id"]==id:
			return row["inventory"]["counts"].get(item,0)
	return 0

func cargo(scene: Node,id: int) -> Dictionary:
	return scene.get("_maintenance").supply_cargo(id)

func thaw(scene: Node,state: Dictionary) -> bool:
	var ok: bool=scene.restore_play_state(state)
	scene.get_node("Actors/Player").set_physics_process(false)
	return ok

func until_action(scene: Node,id: int,action: String,cycles: int=120) -> bool:
	for i in range(cycles):
		ticks(scene,6)
		if scene.simulation().npc_supply_actions().get(id,{}).get("action")==action:
			return true
	return false

func needs_section(value: Dictionary) -> Dictionary:
	if value.has("npc") and typeof(value["npc"])==TYPE_DICTIONARY:
		return value["npc"]
	for key in value:
		if typeof(value[key])==TYPE_DICTIONARY:
			var found:=needs_section(value[key])
			if not found.is_empty():
				return found
	return {}

func _run() -> void:
	var scene:=fixture()
	var maintenance: RefCounted = scene.get("_maintenance")
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var legacy: Dictionary = scene.capture_play_state()
	check(legacy.get("schema")==20 and source(scene)==3 and stock(scene)==0 and cargo(scene,worker).is_empty(),"initial legacy state")
	var original_pack: Dictionary = scene.get("_survival").status_view()["pack"]["counts"]
	check(maintenance.supply_sources(1,worker,{}).is_empty(),"default opt-out")
	check(not maintenance.toggle_supply(99,"water") and not maintenance.toggle_supply(1,"food_fresh"),"invalid base and perishables refused")
	ticks(scene,24)
	check(source(scene)==3 and stock(scene)==0,"idle without permission")
	check(scene._shelter_command(KEY_F6,SITE),"community opens")
	for i in range(4):
		check(scene._shelter_command(KEY_7,SITE),"select stock item")
	check(scene._shelter_command(KEY_F3,SITE) and maintenance.supply_enabled(1,"water") and not maintenance.supply_enabled(1,"food"),"F3 selected-item opt-in")
	var marked: Dictionary = scene.capture_play_state()
	check(marked.get("schema")==25 and marked.get("supply_marks")==[{"base":1,"item":"water"}] and marked.get("cargo")==[],"schema 25 authorized only")
	var raw:=Codec.encode(marked,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state")==marked,"binary roundtrip")
	check(Previous.decode(raw,1).get("status")=="incompatible","previous reader rejects new schema")
	var bad_raw:=raw.duplicate()
	bad_raw[16]^=1
	check(Codec.decode(bad_raw,1).get("status")=="corrupt","digest tamper")
	var bounded:=raw.slice(0,raw.size()-Codec.DIGEST_SIZE)
	bounded.encode_s32(20,Codec.MAX_CARGO+1)
	bounded.append_array(Legacy.digest(bounded))
	check(Codec.decode(bounded,1).get("status")=="corrupt","bounded cargo count")
	var targets: Array = maintenance.supply_sources(1,worker,{})
	check(targets.size()==1 and targets[0]["source"]==1,"only marked external source")
	check(maintenance.supply_sources(1,stranger,{}).is_empty() and maintenance.supply_sources(1,1,{}).is_empty() and maintenance.supply_sources(1,worker,{1:true}).is_empty(),"stranger, player and reserved source excluded")
	if targets.is_empty() or failures>0:
		scene.queue_free()
		await process_frame
		quit(1)
		return
	check(not maintenance.commit_supply_pickup(1,worker,targets[0]) and not maintenance.commit_supply_pickup(1,stranger,targets[0]),"remote or unaffiliated pickup denied")
	var origin: Vector2i = actors.actor_view(worker)["pixel"]
	ticks(scene,6)
	var next: Vector2i = actors.actor_view(worker)["pixel"]
	check(origin!=next and origin.distance_squared_to(next)<=64 and scene.get("_shelter").can_step(origin,next-origin,0) and source(scene)==3,"legal walk, no debit on route")
	check(until_action(scene,worker,"pickup"),"actual pickup action")
	check(not scene.get("_bases").worker_inside(1,worker) and source(scene)==2 and stock(scene)==0 and cargo(scene,worker)=={"worker":worker,"base":1,"source":1,"item":"water"},"pickup physically outside, source debit without remote credit")
	check(not maintenance.commit_supply_pickup(1,worker,targets[0]) and not maintenance.commit_supply_deposit(1,worker),"single cargo and remote deposit denied")
	var carried: Dictionary = scene.capture_play_state()
	check(carried.get("schema")==25 and carried.get("cargo")==[cargo(scene,worker)] and Codec.decode(Codec.encode(carried,2),2).get("state")==carried,"in-flight save roundtrip")
	for change in ["worker","base","source","item","duplicate"]:
		var bad:=carried.duplicate(true)
		match change:
			"worker": bad["cargo"][0]["worker"]=1
			"base": bad["cargo"][0]["base"]=99
			"source": bad["cargo"][0]["source"]=99
			"item": bad["cargo"][0]["item"]="food_fresh"
			"duplicate": bad["cargo"].append(bad["cargo"][0].duplicate(true))
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==carried,"invalid cargo atomic rejection: "+change)
	for change in ["base","item","duplicate"]:
		var bad:=marked.duplicate(true)
		match change:
			"base": bad["supply_marks"][0]["base"]=99
			"item": bad["supply_marks"][0]["item"]="food_fresh"
			"duplicate": bad["supply_marks"].append(bad["supply_marks"][0].duplicate(true))
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==carried,"invalid mark atomic rejection: "+change)
	var dir:=ProjectSettings.globalize_path("user://oz-supply-test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==carried,"F5 in flight")
	check(until_action(scene,worker,"deposit"),"physical return and deposit")
	check(scene.get("_bases").worker_inside(1,worker) and stock(scene)==1 and source(scene)==2 and cargo(scene,worker).is_empty(),"deposit once and clear cargo")
	var delivered: Dictionary = scene.capture_play_state()
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==carried,"F9 restores cargo, no duplicate source")
	check(until_action(scene,worker,"deposit") and scene.capture_play_state()==delivered,"deterministic cargo replay")
	ticks(scene,360)
	check(stock(scene)==3 and source(scene)==0 and cargo(scene,worker).is_empty(),"all three water units conserved across trips")
	check(scene.get("_survival").status_view()["pack"]["counts"]==original_pack,"no player pack debit")

	check(thaw(scene,carried),"restore for revocation")
	maintenance=scene.get("_maintenance")
	check(maintenance.toggle_supply(1,"water") and not maintenance.supply_enabled(1,"water"),"stop new collection with existing cargo")
	check(until_action(scene,worker,"deposit"),"already carried item safely delivered")
	ticks(scene,180)
	check(stock(scene)==1 and source(scene)==2 and scene.capture_play_state().get("schema")==20,"revocation stops new trips and removes empty envelope")
	check(thaw(scene,carried),"restore for full destination")
	maintenance=scene.get("_maintenance")
	# Capacity-only sandbox fixture, not a gameplay resource credit.
	var full: RefCounted = maintenance._new_stock()
	check(full.apply({"water":20}),"full item capacity fixture")
	maintenance._stocks[1]=full
	ticks(scene,180)
	check(stock(scene)==20 and source(scene)==2 and not cargo(scene,worker).is_empty(),"full stock retains physical cargo without duplicate credit")
	check(full.apply({"water":-1}) and until_action(scene,worker,"deposit"),"free capacity resumes delivery")
	check(stock(scene)==20 and source(scene)==2 and cargo(scene,worker).is_empty(),"one unit resumes exactly once")

	check(thaw(scene,carried),"restore for death")
	check(scene.simulation().registry.mark_dead(worker),"carrier dies")
	ticks(scene,120)
	var dead: Dictionary=scene.capture_play_state()
	check(stock(scene)==0 and source(scene)==2 and not cargo(scene,worker).is_empty() and Codec.decode(Codec.encode(dead,1),1).get("state")==dead,"dead carrier cargo remains inaccessible, no free credit")
	check(thaw(scene,carried),"restore for abandonment")
	check(scene._base_command(KEY_N) and not scene.get("_maintenance").supply_enabled(1,"water"),"abandon revokes authorization")
	ticks(scene,120)
	check(stock(scene)==0 and source(scene)==2 and not cargo(scene,worker).is_empty(),"abandonment retains cargo without credit")
	check(scene._base_command(KEY_B) and not scene.get("_maintenance").supply_enabled(1,"water"),"reclaim does not restore opt-in")

	check(thaw(scene,marked),"restore for danger")
	sim=scene.simulation()
	actors=sim.registry
	var at: Vector2i = actors.actor_view(worker)["pixel"]
	var enemy: int = actors.spawn_at(at+Vector2i(8,0))
	check(enemy>0 and actors.expose(enemy) and actors.advance_ticks(480),"physical threat")
	ticks(scene,6)
	check(sim.npc_supply_actions().is_empty() and source(scene)==3 and cargo(scene,worker).is_empty(),"threat wins")
	check(thaw(scene,marked),"restore for escort")
	var civil:=Civil.new()
	civil.set_order(worker,Civil.Mode.WAIT)
	scene.get("_escort").add(civil)
	ticks(scene,180)
	check(source(scene)==3 and stock(scene)==0,"escort wins")
	var critical:=marked.duplicate(true)
	for n in needs_section(critical)["records"]:
		if n["id"]==worker:
			n["hunger"]=P.LIMIT
			n["intent"]=Priority.Intent.FOOD
	check(thaw(scene,critical),"critical need fixture")
	ticks(scene,6)
	check(scene.simulation().npc_supply_actions().is_empty(),"critical need preempts gathering")

	check(thaw(scene,marked),"restore for local source exclusion")
	maintenance=scene.get("_maintenance")
	check(maintenance.toggle_supply(1,"wood"),"mark wood")
	check(maintenance.supply_sources(1,worker,{}).all(func(row: Dictionary)->bool:return row["item"]!="wood"),"sources inside any claim never looted")
	check(walk_player(scene,Vector2i(32,32)) and scene.get("_bases").create_base(Rect2i(0,0,2,2))==2,"other claim includes water source")
	check(maintenance.supply_sources(1,worker,{}).all(func(row: Dictionary)->bool:return row["source"]!=1),"foreign source excluded")

	check(thaw(scene,marked),"restore for stock target")
	maintenance=scene.get("_maintenance")
	var target_stock: RefCounted = maintenance._new_stock()
	check(target_stock.apply({"water":4}),"target quantity fixture")
	maintenance._stocks[1]=target_stock
	ticks(scene,180)
	check(stock(scene)==4 and source(scene)==3 and cargo(scene,worker).is_empty(),"target quantity stops unnecessary trips")

	check(thaw(scene,marked),"restore for absent owner")
	check(walk_player(scene,Vector2i(176,80)) and not scene.get("_bases").can_access_stock(1),"owner outside claim")
	ticks(scene,360)
	check(stock(scene)==3 and source(scene)==0,"resident supplies stock while owner away in active region")

	check(thaw(scene,marked),"restore for several authorizations")
	maintenance=scene.get("_maintenance")
	check(maintenance.toggle_supply(1,"food"),"separately authorize shelf-stable food")
	var multi: Dictionary=scene.capture_play_state()
	check(multi.get("supply_marks")==[{"base":1,"item":"water"},{"base":1,"item":"food"}] and Codec.decode(Codec.encode(multi,1),1).get("state")==multi,"ordered independent authorizations")
	ticks(scene,600)
	check(stock(scene)==3 and stock(scene,"food")==3 and source(scene,1,"food")==0,"both authorized resources delivered without minting")
	check(thaw(scene,marked),"restore for competing workers")
	sim=scene.simulation()
	actors=sim.registry
	var second: int=actors.spawn_at(Vector2i(88,56))
	check(second>0 and scene.get("_agriculture").planting_orders().enroll(1,second),"second member")
	ticks(scene,480)
	check(source(scene)==0 and stock(scene)==3 and cargo(scene,worker).is_empty() and cargo(scene,second).is_empty(),"two workers conserve exact source quantities")

	check(thaw(scene,marked),"restore for nested codec")
	check(scene.get("_maintenance").toggle_worker_repair(1),"enable repair as well")
	var nested: Dictionary=scene.capture_play_state()
	check(nested["world"].get("schema")==24 and Codec.decode(Codec.encode(nested,3),3).get("state")==nested,"schema 24 nested with 25")
	check(thaw(scene,legacy) and not scene.get("_maintenance").supply_enabled(1,"water") and cargo(scene,worker).is_empty(),"legacy migration no invented cargo or permissions")
	scene.queue_free()
	await process_frame
	print("AUTO SUPPLY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
