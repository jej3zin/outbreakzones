extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/auto_farm_codec.gd")
const Previous = preload("res://shelter/npc_injury_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Route = preload("res://shelter/auto_farm_route.gd")
const Placement = preload("res://shelter/placement.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Civil = preload("res://shelter/companion.gd")
const A := Vector3i(10,3,0)
const B := Vector3i(11,3,0)
const C := Vector3i(12,3,0)
var checks: int = 0
var failures: int = 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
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
		if origin == target:
			return true
		var diff := target-origin
		var step := Vector2i(clampi(diff.x,-8,8),0) if diff.x != 0 else Vector2i(0,clampi(diff.y,-8,8))
		if not actors.sync_player_position(origin+step,0):
			return false
		body.position = Vector2(origin+step)
	return false

func fixture() -> Node:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var clock: RefCounted = scene.simulation().clock
	check(clock.restore({"schema":1,"day_index":10,"tick_of_day":clock.tick_of_day()}),"dated fixture")
	check(scene._enable_shelter(),"enable shelter")
	for id in range(2,10):
		scene.simulation().registry.mark_dead(id)
	var survival: RefCounted = scene.get("_survival")
	var bases: RefCounted = scene.get("_bases")
	check(survival.take(1,"water",3) and walk_player(scene,Vector2i(32,80)) and survival.take(4,"seed",3),"real supplies")
	check(bases.create_base(Rect2i(0,0,16,12))==1 and survival.transfer_base_stock(1,"seed",3,true) and survival.transfer_base_stock(1,"water",3,true),"base stock")
	return scene

func farm_section(value: Dictionary) -> Dictionary:
	if value.has("plots") and value.has("collectors") and value.has("treatments"):
		return value
	for key in value:
		if typeof(value[key])==TYPE_DICTIONARY:
			var found:=farm_section(value[key])
			if not found.is_empty():
				return found
	return {}

func needs_section(value: Dictionary) -> Dictionary:
	if value.has("npc") and typeof(value["npc"])==TYPE_DICTIONARY:
		return value["npc"]
	for key in value:
		if typeof(value[key])==TYPE_DICTIONARY:
			var found:=needs_section(value[key])
			if not found.is_empty():
				return found
	return {}

func stock(scene: Node) -> Dictionary:
	return scene.get("_maintenance").stock_view(1)["counts"]

func thaw(scene: Node,state: Dictionary) -> bool:
	var ok: bool = scene.restore_play_state(state)
	scene.get_node("Actors/Player").set_physics_process(false)
	return ok

func _run() -> void:
	var scene := fixture()
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var farm: RefCounted = scene.get("_agriculture")
	var board: RefCounted = farm.planting_orders()
	var worker: int = actors.spawn_at(Vector2i(432,80))
	var stranger: int = actors.spawn_at(Vector2i(464,80))
	check(worker>0 and stranger>0 and board.enroll(1,worker),"one recruited resident, one stranger")
	ticks(scene,6)
	var legacy: Dictionary = scene.capture_play_state()
	check(legacy.get("schema")==20 and not Codec.encode(legacy,1).is_empty(),"old schema untouched without authorization")
	check(scene._shelter_command(KEY_F6,A) and scene._shelter_command(KEY_F11,A),"F6/F11 authorize actual tile")
	check(farm.auto_cell_view(A)=={"base":1,"cell":A,"seed":"seed"} and farm.auto_cell_count(1)==1,"exact soil policy")
	check(not farm.toggle_auto_cell(1,Vector3i(10,1,0),"seed") and not farm.toggle_auto_cell(2,B,"seed") and not farm.toggle_auto_cell(1,Vector3i(A.x,A.y,1),"seed"),"street, foreign claim and floor refused")
	check(farm.auto_jobs(1,stranger,{}).is_empty(),"unaffiliated NPC excluded")
	check(board.assign(1,1,worker,A,"seed").get("worker")==worker and farm.auto_jobs(1,worker,{}).is_empty(),"manual order wins")
	check(board.cancel(1) and not farm.auto_jobs(1,worker,{}).is_empty(),"manual cancellation releases target")
	var jobs: Array = farm.auto_jobs(1,worker,{})
	check(jobs.size()==1 and jobs[0]["kind"]==Farm.AutoJob.PLANT and farm.auto_jobs(1,worker,{A:true}).is_empty(),"only marked unreserved job")
	check(not farm.commit_auto_job(1,worker,jobs[0]) and stock(scene)=={"seed":3,"water":3},"remote plant denied")
	var marked: Dictionary = scene.capture_play_state()
	check(marked.get("schema")==23 and marked["auto_cells"]==[{"base":1,"cell":A,"seed":"seed"}],"schema 23 on authorization")
	if marked.get("schema")!=23:
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var raw:=Codec.encode(marked,2)
	check(not raw.is_empty() and Codec.decode(raw,2).get("state")==marked,"binary roundtrip")
	check(Previous.decode(raw,2).get("status")=="incompatible","older reader rejects schema 23")
	var bad_raw:=raw.duplicate()
	bad_raw[16]^=1
	check(Codec.decode(bad_raw,2).get("status")=="corrupt","tampered digest")
	var malformed:=raw.slice(0,raw.size()-Codec.DIGEST_SIZE)
	malformed.encode_s32(16,Farm.AUTO_MAX_CELLS+1)
	malformed.append_array(Legacy.digest(malformed))
	check(Codec.decode(malformed,2).get("status")=="corrupt","bounded count with valid digest")
	for mutation in ["base","floor","street","seed","duplicate","float","outside","nested"]:
		var bad:=marked.duplicate(true)
		var row: Dictionary=bad["auto_cells"][0]
		match mutation:
			"base": row["base"]=99
			"floor": row["cell"]=Vector3i(A.x,A.y,1)
			"street": row["cell"]=Vector3i(10,1,0)
			"seed": row["seed"]="invalid"
			"duplicate": bad["auto_cells"].append(row.duplicate())
			"float": row["base"]=1.0
			"outside": row["cell"]=Vector3i(1000,1000,0)
			"nested": bad["world"]["schema"]=19
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==marked,"atomic invalid mark: "+mutation)
	# Manual UI mode is transient; the authorized zone survives F5/F9.
	var dir:=ProjectSettings.globalize_path("user://oz-auto-farm-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var old_store:=Store.new(dir,Previous)
	check(old_store.save(legacy).get("generation")==1,"old generation")
	var store:=Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==marked and store.load_latest().get("generation")==2,"F5 saves authorization")
	var pos: Vector2i=actors.actor_view(worker)["pixel"]
	ticks(scene,6)
	var next: Vector2i=actors.actor_view(worker)["pixel"]
	check(pos!=next and pos.distance_squared_to(next)<=64 and scene.get("_shelter").can_step(pos,next-pos,0) and stock(scene)=={"seed":3,"water":3},"real route without early debit")
	var mid: Dictionary=scene.capture_play_state()
	ticks(scene,90)
	var planted: Dictionary=scene.capture_play_state()
	check(farm.has_plot(A) and not farm.has_plot(B) and stock(scene)=={"seed":2,"water":2},"real autonomous planting in marked cell only")
	check(board.next_id()==2,"no automatic pollution of manual ledger")
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==marked and scene.get("_agriculture").auto_cell_view(A).get("seed")=="seed","F9 restores authorization")
	ticks(scene,6)
	check(scene.capture_play_state()==mid,"deterministic route first step")
	ticks(scene,90)
	check(scene.capture_play_state()==planted,"deterministic plant continuation")
	# Restore a valid dry crop fixture using the real composite codec. Production
	# maturation is separately exercised by the farm/calendar regression suite.
	var dry: Dictionary=planted.duplicate(true)
	var row: Dictionary=farm_section(dry)["plots"][0]
	row["moisture"]=0
	row["planted_day"]=farm_section(dry)["day"]-2
	check(thaw(scene,dry),"dry plot fixture")
	sim=scene.simulation()
	farm=scene.get("_agriculture")
	ticks(scene,90)
	check(farm.plot_view(A)["moisture"]==2 and stock(scene)=={"seed":2,"water":1},"paid irrigation preserves last potable water")
	var watered: Dictionary=scene.capture_play_state()
	var dry_again: Dictionary=watered.duplicate(true)
	farm_section(dry_again)["plots"][0]["moisture"]=0
	check(thaw(scene,dry_again),"dry again with one water")
	ticks(scene,60)
	check(scene.get("_agriculture").plot_view(A)["moisture"]==0 and stock(scene).get("water")==1,"water reserve never spent by autonomy")
	var raw_water: Dictionary=dry_again.duplicate(true)
	var section:=farm_section(raw_water)
	section["collectors"].append({"id":1,"installed_day":section["day"]-2,"reserve":2,"requested":true,"enabled":true,"last_collected":0,"last_used":0})
	check(thaw(scene,raw_water),"valid enabled raw water fixture")
	ticks(scene,90)
	check(scene.get("_agriculture").plot_view(A)["moisture"]==2 and scene.get("_agriculture").collector_view(1)["reserve"]==1 and stock(scene).get("water")==1,"raw irrigation debits rainwater without creating potable water")
	section["collectors"][0]["enabled"]=false
	section["collectors"][0]["requested"]=false
	check(thaw(scene,raw_water),"disabled raw water fixture")
	ticks(scene,60)
	check(scene.get("_agriculture").plot_view(A)["moisture"]==0 and scene.get("_agriculture").collector_view(1)["reserve"]==2 and stock(scene).get("water")==1,"disabled collector respected")
	var mature: Dictionary=planted.duplicate(true)
	farm_section(mature)["plots"][0]["growth"]=3
	farm_section(mature)["plots"][0]["planted_day"]=farm_section(mature)["day"]-4
	check(thaw(scene,mature),"mature plot fixture")
	farm=scene.get("_agriculture")
	check(walk_player(scene,Vector2i(32,32)) and walk_player(scene,Vector2i(528,32)) and not scene.get("_bases").can_access_stock(1),"player walks out of claim, resident stays active")
	ticks(scene,90)
	check(farm.has_plot(A) and farm.plot_view(A)["growth"]==0 and stock(scene)=={"seed":3,"water":1,"food_fresh":3},"harvest exactly once, replant with remaining surplus")
	ticks(scene,60)
	check(stock(scene)=={"seed":3,"water":1,"food_fresh":3},"no yield/debit repeat")
	# Restore a world in which the same worker is too hungry to perform work.
	var critical: Dictionary=marked.duplicate(true)
	for n in needs_section(critical)["records"]:
		if n["id"]==worker:
			n["hunger"]=P.LIMIT
			n["intent"]=Priority.Intent.FOOD
	check(thaw(scene,critical),"critical needs fixture")
	ticks(scene,12)
	check(not scene.get("_agriculture").has_plot(A),"critical needs interrupt work")
	check(thaw(scene,marked),"restore for threat interruption")
	sim=scene.simulation()
	actors=sim.registry
	var at: Vector2i=actors.actor_view(worker)["pixel"]
	var enemy: int=actors.spawn_at(at+Vector2i(8,0))
	check(enemy>0 and actors.expose(enemy) and actors.advance_ticks(480),"real nearby infectant")
	ticks(scene,6)
	check(actors.actor_view(worker)["state"]==Registry.State.FLEE and not scene.get("_agriculture").has_plot(A) and stock(scene)=={"seed":3,"water":3},"danger preempts authorized job")
	check(actors.mark_dead(enemy),"remove danger")
	ticks(scene,6)
	check(actors.actor_view(worker)["state"]==Registry.State.ROUTINE,"re-evaluate after danger")
	# Explicit group membership/WAIT must win over automatic work.
	check(thaw(scene,marked),"restore marked world")
	farm=scene.get("_agriculture")
	var civil:=Civil.new()
	civil.set_order(worker,Civil.Mode.WAIT)
	scene.get("_escort").add(civil)
	ticks(scene,60)
	check(not farm.has_plot(A) and stock(scene)=={"seed":3,"water":3},"explicit escort order wins")
	# Remove authorization via F11, persists empty schema; no work follows.
	check(thaw(scene,marked) and scene._shelter_command(KEY_F6,A) and scene._shelter_command(KEY_F11,A),"unmark from UI")
	ticks(scene,90)
	farm=scene.get("_agriculture")
	var empty: Dictionary=scene.capture_play_state()
	check(empty.get("schema")==23 and empty["auto_cells"].is_empty() and not farm.has_plot(A),"no downgrade or work after unmark")
	check(thaw(scene,marked) and scene._base_command(KEY_N),"abandon claim")
	check(scene._base_command(KEY_B) and scene.get("_agriculture").auto_cell_view(A).is_empty(),"reclaim does not restore old permission")
	var d:=DirAccess.open(dir)
	if d!=null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	# Two workers compete for one authorized cell and one usable water unit.
	scene=fixture()
	sim=scene.simulation()
	actors=sim.registry
	farm=scene.get("_agriculture")
	board=farm.planting_orders()
	worker=actors.spawn_at(Vector2i(336,56))
	var other: int=actors.spawn_at(Vector2i(360,56))
	check(board.enroll(1,worker) and board.enroll(1,other) and scene.get("_survival").transfer_base_stock(1,"water",1,false),"two workers, one surplus water")
	ticks(scene,6)
	check(farm.toggle_auto_cell(1,A,"seed") and farm.toggle_auto_cell(1,B,"seed"),"two marked cells")
	ticks(scene,90)
	check(farm.snapshot()["plots"].size()==1 and stock(scene)=={"seed":2,"water":1},"competition cannot spend reserve or duplicate plot")
	scene.queue_free()
	await process_frame
	print("C02C AUTO FARM: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
