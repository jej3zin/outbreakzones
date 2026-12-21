extends "res://tests/test_auto_resident.gd"
const ExpCodec = preload("res://shelter/expedition_codec.gd")
const ScoutCodec = preload("res://shelter/scout_memory_codec.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Route = preload("res://shelter/ration_route.gd")

func mission(scene: Node) -> Dictionary:
	return scene.get("_maintenance").expedition_view(1)

func outside_local(scene: Node) -> bool:
	var bounds: Rect2i=scene.get("_bases").base_view(1)["bounds"]
	var pos: Vector2i=scene.simulation().registry.actor_view(worker)["pixel"]
	return not Route.bounds_pixels(bounds).grow(Route.FORAGE_MARGIN).has_point(pos)

func prepare() -> Node:
	var scene:=repair_fixture()
	check(enroll(scene,BARRIER),"normal autonomous enrollment")
	return scene

func await_departure(scene: Node,cycles: int=2200) -> bool:
	for i in range(cycles):
		ticks(scene,6)
		if mission(scene).get("phase")==Maintenance.EXP_OUT:
			return true
	return false

func await_remote(scene: Node,cycles: int=400) -> bool:
	for i in range(cycles):
		ticks(scene,6)
		if outside_local(scene):
			return true
	return false

func await_home(scene: Node,cycles: int=600) -> bool:
	for i in range(cycles):
		ticks(scene,6)
		if mission(scene).get("phase")==Maintenance.EXP_IDLE and scene.get("_bases").worker_inside(1,worker):
			return true
	return false

func _run() -> void:
	var scene:=prepare()
	var maintenance: RefCounted=scene.get("_maintenance")
	check(mission(scene).is_empty() and not maintenance.start_expedition(1,worker),"no immediate unlearned expedition")
	var baseline: Dictionary=scene.capture_play_state()
	check(baseline.get("schema")==26,"previous save before expedition")
	var departed:=await_departure(scene)
	check(departed,"autonomous departure after local tours")
	if not departed:
		print("TRACE departure ",maintenance.scout_memory_checkpoint(),scene.simulation().npc_needs_view(worker))
		scene.queue_free()
		await process_frame
		quit(1)
		return
	check(hp(scene)==80,"repair precedes exploration")
	print("TRACE mission ",mission(scene))
	var active: Dictionary=scene.capture_play_state()
	check(active.get("schema")==28 and active["world"].get("schema")==27,"mission envelope roundtrip")
	var raw:=ExpCodec.encode(active,1)
	check(not raw.is_empty() and ExpCodec.decode(raw,1).get("state")==active,"binary exact")
	check(ScoutCodec.decode(raw,1).get("status")=="incompatible","previous reader")
	if raw.size()>20:
		raw[16]^=1
		check(ExpCodec.decode(raw,1).get("status")=="corrupt","tampered mission")
	for m in ["worker","base","phase","tick","target","duplicate"]:
		var bad:=active.duplicate(true)
		match m:
			"worker": bad["expeditions"][0]["worker"]=1
			"base": bad["expeditions"][0]["base"]=99
			"phase": bad["expeditions"][0]["phase"]=3
			"tick": bad["expeditions"][0]["tick"]=99999999999999
			"target": bad["expeditions"][0]["target"]=Vector2i(999999,999999)
			"duplicate": bad["expeditions"].append(bad["expeditions"][0].duplicate())
		check(ExpCodec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==active,"atomic invalid "+m)
	check(await_remote(scene),"resident physically exceeds previous radius")
	if not outside_local(scene):
		print("TRACE no remote ",mission(scene),scene.simulation().registry.actor_view(worker))
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var remote: Dictionary=scene.capture_play_state()
	var dir:=ProjectSettings.globalize_path("user://oz-expedition-test-%d"%OS.get_process_id())
	var store:=Store.new(dir,ExpCodec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==remote,"F5 while abroad")
	ticks(scene,36)
	var replay: Dictionary=scene.capture_play_state()
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==remote,"F9 while abroad")
	ticks(scene,36)
	check(scene.capture_play_state()==replay,"deterministic next steps")
	check(thaw(scene,remote),"restore for normal expedition")
	check(await_home(scene),"normal mission returns physically")
	print("TRACE returned ",mission(scene)," stock ",stock(scene,"wood")," water ",stock(scene)," source ",source(scene))
	check(not scene.get("_maintenance").start_expedition(1,worker),"cooldown prevents immediate expedition")
	check(thaw(scene,remote),"restore for recall")
	check(scene._shelter_command(KEY_F6,BARRIER) and scene._shelter_command(KEY_F4,BARRIER),"F4 recalls while outside")
	check(mission(scene).get("phase")==Maintenance.EXP_RETURN and scene.get("_maintenance").autonomy_status(1)=="OFF","pausing forbids new expedition, preserves return")
	check(await_home(scene),"paused worker returns")
	var paused: Dictionary=scene.capture_play_state()
	check(paused.get("schema")==28 and ExpCodec.decode(ExpCodec.encode(paused,2),2).get("state")==paused,"cooldown persists")
	check(thaw(scene,paused) and not scene.get("_maintenance").start_expedition(1,worker),"paused save cannot depart")
	check(thaw(scene,remote),"restore for inactive region")
	var abroad: Vector2i=scene.simulation().registry.actor_view(worker)["pixel"]
	var dormant: Dictionary=mission(scene)
	check(scene.simulation().registry.sync_active(Vector2i(-4,-4)) and worker not in scene.simulation().registry.active_ids(),"region deactivated")
	scene.simulation()._civilian_cycle()
	check(scene.simulation().registry.actor_view(worker)["pixel"]==abroad and mission(scene)==dormant,"inactive mission pauses without remote movement")
	check(thaw(scene,remote),"restore for danger")
	var sim: RefCounted=scene.simulation()
	var at: Vector2i=sim.registry.actor_view(worker)["pixel"]
	var enemy: int=sim.registry.spawn_at(at+Vector2i(8,0))
	if enemy==0: enemy=sim.registry.spawn_at(at+Vector2i(0,8))
	check(enemy>0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480),"perceived threat")
	ticks(scene,6)
	check(mission(scene).get("phase")==Maintenance.EXP_RETURN and sim.npc_scouting(worker)!="expedition","danger recalls expedition")
	check(thaw(scene,remote),"restore for physiological reserve")
	var tired:=remote.duplicate(true)
	for row in needs_section(tired)["records"]:
		if row["id"]==worker:
			row["energy"]=P.LIMIT*45/100
	check(thaw(scene,tired),"low reserve fixture")
	ticks(scene,6)
	check(mission(scene).get("phase")==Maintenance.EXP_RETURN,"reserve triggers recall")
	check(thaw(scene,remote),"restore for death")
	check(scene.simulation().registry.mark_dead(worker),"resident death")
	ticks(scene,6)
	check(mission(scene).get("phase")==Maintenance.EXP_IDLE,"dead worker releases expedition slot")
	check(thaw(scene,remote),"restore for manual recall")
	check(scene._shelter_command(KEY_F6,BARRIER),"open base panel")
	scene.set("_worker",worker) # same persisted UI selection from departure
	check(not scene._shelter_command(KEY_F10,BARRIER) and mission(scene).get("phase")==Maintenance.EXP_RETURN and not scene.get("_agriculture").planting_orders().busy(worker),"remote manual order requests return instead of trapping worker")
	check(thaw(scene,remote),"restore for abandonment")
	check(scene._base_command(KEY_N) and mission(scene).get("phase")==Maintenance.EXP_IDLE,"abandon cancels mission, not teleport")
	check(outside_local(scene),"no teleport on abandonment")
	check(thaw(scene,baseline) and mission(scene).is_empty(),"legacy does not invent mission")
	# Allow further autonomous patrol/expedition cycles. A real distant
	# pickup must originate outside pre-R7c territory and return physically.
	var picked: Dictionary={}
	var before_source:=0
	var before_stock:=0
	var distant_cargo: Dictionary={}
	for i in range(3800):
		ticks(scene,6)
		var action: Dictionary=scene.simulation().npc_supply_actions().get(worker,{})
		if action.get("action")=="pickup" and outside_local(scene):
			picked=action
			before_source=source(scene,action["source"],action["item"])
			before_stock=stock(scene,action["item"])
			distant_cargo=scene.capture_play_state()
			break
	check(not picked.is_empty(),"actual distant pickup, not created inventory")
	if not picked.is_empty():
		check(mission(scene).get("phase")==Maintenance.EXP_RETURN and not cargo(scene,worker).is_empty(),"distant load triggers return")
		check(distant_cargo.get("schema")==28 and ExpCodec.decode(ExpCodec.encode(distant_cargo,3),3).get("state")==distant_cargo,"distant cargo persisted")
		check(until_action(scene,worker,"deposit",600),"return and deposit from remote source")
		check(source(scene,picked["source"],picked["item"])==before_source and stock(scene,picked["item"])==before_stock+1 and cargo(scene,worker).is_empty(),"exact physical conservation across expanded route")
		var delivered: Dictionary=scene.capture_play_state()
		check(thaw(scene,distant_cargo) and until_action(scene,worker,"deposit",600) and scene.capture_play_state()==delivered,"distant cargo deterministic replay")
		check(thaw(scene,distant_cargo),"restore for cargo recall")
		check(scene._shelter_command(KEY_F6,BARRIER) and scene._shelter_command(KEY_F4,BARRIER),"pause with remote cargo")
		check(until_action(scene,worker,"deposit",600) and stock(scene,picked["item"])==before_stock+1 and source(scene,picked["source"],picked["item"])==before_source,"paused committed cargo safely delivered")
	else:
		print("TRACE after distant collection attempt ",mission(scene),scene.get("_maintenance").scout_memory_checkpoint())
	scene.queue_free()
	await process_frame
	print("EXPEDITION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
