extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/auto_repair_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Civil = preload("res://shelter/companion.gd")
const A := Vector3i(10,3,0)
const B := Vector3i(11,3,0)
const C := Vector3i(13,3,0)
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
	check(scene._enable_shelter(),"shelter")
	for id in range(2,10):
		scene.simulation().registry.mark_dead(id)
	var survival: RefCounted = scene.get("_survival")
	var bases: RefCounted = scene.get("_bases")
	var site: RefCounted = scene.get("_shelter")
	check(walk_player(scene,Vector2i(64,32)) and survival.take(2,"wood",2),"real wood source 2")
	check(walk_player(scene,Vector2i(96,80)) and survival.take(3,"wood",6) and survival.take(3,"scrap",2),"real wood and scrap source 3")
	check(bases.create_base(Rect2i(0,0,16,12))==1,"claim")
	check(walk_player(scene,Vector2i(336,80)) and survival.build_shelter(site,A,"barricade"),"build first barrier")
	check(walk_player(scene,Vector2i(432,80)) and survival.build_shelter(site,C,"barricade"),"build second barrier")
	check(survival.transfer_base_stock(1,"wood",3,true) and survival.status_view()["pack"]["counts"].get("wood")==1,"deposit real materials")
	check(site.damage_structure(A,70) and site.damage_structure(C,20),"real localized damage")
	return scene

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

func hp(scene: Node,cell: Vector3i) -> int:
	return scene.get("_shelter").structure_view(cell).get("hp",0)

func _run() -> void:
	var scene := fixture()
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var farm: RefCounted = scene.get("_agriculture")
	var board: RefCounted = farm.planting_orders()
	var maintenance: RefCounted = scene.get("_maintenance")
	var worker: int = actors.spawn_at(Vector2i(464,80))
	var stranger: int = actors.spawn_at(Vector2i(336,48))
	check(worker>0 and stranger>0 and board.enroll(1,worker),"resident and stranger")
	ticks(scene,6)
	var legacy: Dictionary = scene.capture_play_state()
	check(legacy.get("schema")==20 and maintenance.worker_repair_jobs(1,worker,{}).is_empty(),"no permission no work")
	check(scene._shelter_command(KEY_F6,A) and scene._shelter_command(KEY_F12,A),"F12 authorizes")
	var jobs: Array = maintenance.worker_repair_jobs(1,worker,{})
	check(jobs.size()==1 and jobs[0]["cell"]==A and jobs[0]["hp"]==30,"only sufficiently damaged structure")
	check(maintenance.worker_repair_jobs(1,stranger,{}).is_empty() and maintenance.worker_repair_jobs(1,worker,{A:true}).is_empty(),"stranger and reservation")
	check(not maintenance.commit_worker_repair(1,A,worker) and not maintenance.commit_worker_repair(1,A,stranger) and hp(scene,A)==30 and stock(scene)=={"wood":3},"remote and stranger repair refused")
	check(not board.assign(1,1,worker,B,"seed").is_empty() and maintenance.worker_repair_jobs(1,worker,{}).is_empty(),"manual order wins")
	check(board.cancel(1),"cancel manual order")
	var marked: Dictionary = scene.capture_play_state()
	check(marked.get("schema")==24 and marked.get("repair_bases")==[1],"schema 24 permission")
	var dir:=ProjectSettings.globalize_path("user://oz-worker-repair-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==marked,"F5 permission")

	var origin: Vector2i = actors.actor_view(worker)["pixel"]
	ticks(scene,6)
	var next: Vector2i = actors.actor_view(worker)["pixel"]
	check(origin!=next and origin.distance_squared_to(next)<=64 and scene.get("_shelter").can_step(origin,next-origin,0) and stock(scene)=={"wood":3},"actual legal step before debit")
	var mid: Dictionary=scene.capture_play_state()
	var actions := 0
	var first_tick := -1
	var stranger_worked := false
	for i in range(360):
		ticks(scene,6)
		var current: Dictionary = sim.npc_repair_actions()
		if current.has(worker):
			actions += 1
			if actions==1:
				first_tick=i
				check(hp(scene,A)==55 and stock(scene)=={"wood":2},"first repair consumes exactly one material")
		stranger_worked = stranger_worked or current.has(stranger)
		if actions==2:
			break
	check(not stranger_worked,"stranger never works")
	check(actions==2 and first_tick>=0 and hp(scene,A)==80 and hp(scene,C)==80 and stock(scene)=={"wood":1},"two actual repairs, stops below 25 HP damage")
	check(scene.get("_survival").status_view()["pack"]["counts"].get("wood")==1,"player inventory untouched")
	var repaired: Dictionary=scene.capture_play_state()
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==marked,"F9 restores")
	ticks(scene,6)
	check(scene.capture_play_state()==mid,"identical first step")
	sim=scene.simulation()
	for i in range(360):
		ticks(scene,6)
		if hp(scene,A)==80:
			break
	check(scene.capture_play_state()==repaired,"identical repair replay")
	check(scene.get("_shelter").damage_structure(C,55),"second damaged barricade")
	ticks(scene,300)
	check(hp(scene,C)==50 and stock(scene).is_empty(),"final material is spent once")
	ticks(scene,60)
	check(hp(scene,C)==50 and stock(scene).is_empty(),"no free repair without materials")

	check(thaw(scene,marked),"restore for manual disable")
	check(scene._shelter_command(KEY_F6,A) and scene._shelter_command(KEY_F12,A),"F12 revoke")
	ticks(scene,150)
	var disabled: Dictionary=scene.capture_play_state()
	check(disabled.get("schema")==20 and not scene.get("_maintenance").worker_repair_enabled(1) and hp(scene,A)==30 and stock(scene)=={"wood":3},"revocation leaves legacy save without permission")
	check(thaw(scene,disabled) and not scene.get("_maintenance").worker_repair_enabled(1),"disabled save stays disabled")

	check(thaw(scene,marked),"restore for danger")
	sim=scene.simulation()
	actors=sim.registry
	var at: Vector2i = actors.actor_view(worker)["pixel"]
	var enemy: int=actors.spawn_at(at+Vector2i(8,0))
	check(enemy>0 and actors.expose(enemy) and actors.advance_ticks(480),"actual threat")
	ticks(scene,6)
	check(actors.actor_view(worker)["state"]==Registry.State.FLEE and sim.npc_repair_actions().is_empty() and stock(scene)=={"wood":3},"danger wins")

	check(thaw(scene,marked),"restore for escort")
	var civil:=Civil.new()
	civil.set_order(worker,Civil.Mode.WAIT)
	scene.get("_escort").add(civil)
	ticks(scene,150)
	check(hp(scene,A)==30 and stock(scene)=={"wood":3},"escort wins")
	var critical:=marked.duplicate(true)
	for n in needs_section(critical)["records"]:
		if n["id"]==worker:
			n["hunger"]=P.LIMIT
			n["intent"]=Priority.Intent.FOOD
	check(thaw(scene,critical),"critical hunger fixture")
	ticks(scene,120)
	check(hp(scene,A)==30 and stock(scene)=={"wood":3},"needs win")

	check(thaw(scene,marked),"restore for absent owner")
	check(walk_player(scene,Vector2i(528,80)) and not scene.get("_bases").can_access_stock(1),"owner leaves claim")
	ticks(scene,300)
	check(hp(scene,A)==80 and stock(scene)=={"wood":1},"resident repairs while owner outside")
	check(thaw(scene,marked),"restore for nested permissions")
	farm=scene.get("_agriculture")
	check(farm.toggle_auto_cell(1,B,"seed"),"authorize separate plot")
	var both: Dictionary=scene.capture_play_state()
	check(both.get("schema")==24 and both["world"].get("schema")==23 and Codec.decode(Codec.encode(both,3),3).get("state")==both,"nested schema 23 and 24")
	check(scene._base_command(KEY_N) and not scene.get("_maintenance").worker_repair_enabled(1) and farm.auto_cell_view(B).is_empty(),"abandon clears both permissions")

	check(thaw(scene,marked) and scene.get("_shelter").damage_structure(A,30),"destroy selected target")
	ticks(scene,150)
	check(hp(scene,A)==0 and stock(scene)=={"wood":3},"destroyed structure cannot be repaired")
	# More damaged target takes precedence, regardless of worker distance.
	check(thaw(scene,marked),"restore for integrity ordering")
	maintenance=scene.get("_maintenance")
	check(scene.get("_shelter").damage_structure(C,65),"second structure now at 15 HP")
	jobs=maintenance.worker_repair_jobs(1,worker,{})
	check(jobs.size()==2 and jobs[0]["cell"]==C and jobs[1]["cell"]==A,"priority by relative structural integrity")
	# Repair precedes otherwise eligible agricultural work in the same cycle.
	check(thaw(scene,marked),"restore for competing work")
	sim=scene.simulation()
	var survival: RefCounted = scene.get("_survival")
	check(walk_player(scene,Vector2i(32,32)) and survival.take(1,"water",3) and walk_player(scene,Vector2i(32,80)) and survival.take(4,"seed",2),"real farm inputs")
	check(survival.transfer_base_stock(1,"seed",2,true) and survival.transfer_base_stock(1,"water",3,true),"deposit farm inputs")
	farm=scene.get("_agriculture")
	check(farm.toggle_auto_cell(1,B,"seed") and not farm.auto_jobs(1,worker,{}).is_empty(),"farm task eligible")
	var repair_first := false
	for i in range(360):
		ticks(scene,6)
		if not sim.npc_repair_actions().is_empty():
			repair_first = sim.npc_repair_actions().has(worker) and sim.npc_farm_actions().is_empty() and stock(scene).get("seed")==2
			break
		if not sim.npc_farm_actions().is_empty():
			break
	check(repair_first,"structural repair before farming when both are eligible")
	check(thaw(scene,marked),"restore for competition")
	sim=scene.simulation()
	actors=sim.registry
	farm=scene.get("_agriculture")
	board=farm.planting_orders()
	var competitor: int=actors.spawn_at(Vector2i(336,56))
	check(competitor>0 and board.enroll(1,competitor),"second resident")
	ticks(scene,300)
	check(hp(scene,A)==80 and stock(scene)=={"wood":1},"competing workers make only two valid repairs")
	if DirAccess.dir_exists_absolute(dir):
		var d:=DirAccess.open(dir)
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	print("AUTO REPAIR BEHAVIOR: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
