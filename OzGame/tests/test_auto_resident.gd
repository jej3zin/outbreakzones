extends "res://tests/test_auto_supply.gd"
const AutoCodec = preload("res://shelter/auto_resident_codec.gd")
const BARRIER := Vector3i(10,3,0)

func enroll(scene: Node,cell: Vector3i) -> bool:
	return scene._shelter_command(KEY_F6,cell) and scene._shelter_command(KEY_F7,cell) and scene.get("_worker")==worker and scene._shelter_command(KEY_F8,cell)

func supply_fixture() -> Node:
	var scene:=fixture()
	check(scene.get("_agriculture").planting_orders().leave(worker),"start with unlinked civilian")
	return scene

func repair_fixture() -> Node:
	var scene=Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var clock: RefCounted=scene.simulation().clock
	check(clock.restore({"schema":1,"day_index":10,"tick_of_day":clock.tick_of_day()}),"dated rural base")
	check(scene._enable_shelter(),"enable rural shelter")
	for id in range(2,10):
		scene.simulation().registry.mark_dead(id)
	var survival: RefCounted=scene.get("_survival")
	check(walk_player(scene,Vector2i(64,32)) and survival.take(2,"wood",2),"real wood source")
	check(walk_player(scene,Vector2i(96,80)) and survival.take(3,"wood",4) and survival.take(3,"scrap",1),"real supplies")
	check(walk_player(scene,Vector2i(336,80)) and scene.get("_bases").create_base(Rect2i(10,2,4,3))==1,"rural claim")
	check(survival.build_shelter(scene.get("_shelter"),BARRIER,"barricade") and survival.transfer_base_stock(1,"wood",3,true),"built and stocked")
	check(scene.get("_shelter").damage_structure(BARRIER,70),"localized damage")
	worker=scene.simulation().registry.spawn_at(Vector2i(400,80))
	check(worker>0,"unlinked rural worker")
	return scene

func hp(scene: Node) -> int:
	return scene.get("_shelter").structure_view(BARRIER).get("hp",0)

func _run() -> void:
	var scene:=fixture()
	var maintenance: RefCounted=scene.get("_maintenance")
	var legacy: Dictionary=scene.capture_play_state()
	check(maintenance.autonomy_status(1)=="OFF" and not maintenance.autonomy_initialized(1),"existing unconfigured resident unchanged")
	check(thaw(scene,legacy),"legacy restore")
	maintenance=scene.get("_maintenance")
	check(maintenance.autonomy_status(1)=="OFF","legacy unchanged after loading")
	check(scene.get("_agriculture").planting_orders().leave(worker),"unlink fixture")
	check(enroll(scene,SITE),"first enrollment using real commands")
	check(maintenance.autonomy_status(1)=="AUTO" and maintenance.worker_repair_enabled(1) and maintenance.supply_enabled(1,"water") and maintenance.scout_enabled(1),"all default policies")
	var active: Dictionary=scene.capture_play_state()
	var raw:=AutoCodec.encode(active,1)
	check(active.get("schema")==26 and active.get("initialized")==[1] and active.get("scout_bases")==[1] and active["world"].get("schema")==25,"new schema composition")
	check(not raw.is_empty() and AutoCodec.decode(raw,1).get("state")==active,"policy roundtrip")
	check(Codec.decode(raw,1).get("status")=="incompatible","previous reader incompatible")
	if raw.size()>24:
		raw[20]^=1
		check(AutoCodec.decode(raw,1).get("status")=="corrupt","tampered digest")
	for invalid in [{"initialized":[1,1]},{"initialized":[99]},{"scout_bases":[99]},{"scout_bases":[1,1]},{"initialized":[]}]:
		var bad:=active.duplicate(true)
		bad.merge(invalid,true)
		check(AutoCodec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==active,"invalid policy atomic rejection")
	check(until_action(scene,worker,"pickup"),"uncommanded pickup")
	check(source(scene)<3 and stock(scene)==0 and not cargo(scene,worker).is_empty(),"physical pickup")
	check(until_action(scene,worker,"deposit") and stock(scene)>0,"uncommanded return to stock")
	check(thaw(scene,active),"restore active")
	check(scene._shelter_command(KEY_F6,SITE),"open after load")
	check(scene._shelter_command(KEY_F4,SITE) and scene.get("_maintenance").autonomy_status(1)=="OFF","master pause")
	ticks(scene,180)
	check(source(scene)==3 and stock(scene)==0,"no new gathering after pause")
	var paused: Dictionary=scene.capture_play_state()
	check(paused.get("schema")==26 and paused.get("scout_bases")==[] and paused.get("initialized")==[1] and AutoCodec.decode(AutoCodec.encode(paused,2),2).get("state")==paused,"paused state persists")
	check(thaw(scene,paused),"load paused")
	maintenance=scene.get("_maintenance")
	check(maintenance.autonomy_status(1)=="OFF" and maintenance.initialize_autonomy(1) and maintenance.autonomy_status(1)=="OFF","no silent reset")
	check(scene.get("_agriculture").planting_orders().leave(worker) and enroll(scene,SITE) and maintenance.autonomy_status(1)=="OFF","re-enrollment leaves paused")
	check(scene._shelter_command(KEY_F4,SITE) and maintenance.autonomy_status(1)=="AUTO","resume")
	check(maintenance.toggle_supply(1,"water") and maintenance.autonomy_status(1)=="PARCIAL","individual control")
	check(scene._shelter_command(KEY_F4,SITE) and maintenance.autonomy_status(1)=="AUTO","resume from partial")
	check(scene._base_command(KEY_N) and not maintenance.worker_repair_enabled(1) and not maintenance.scout_enabled(1) and not maintenance.supply_enabled(1,"water"),"abandon revokes policy")
	check(scene._base_command(KEY_B) and maintenance.autonomy_status(1)=="OFF","reclaim remains off")
	scene.queue_free()
	await process_frame
	scene=repair_fixture()
	check(enroll(scene,BARRIER),"rural enrollment")
	check(hp(scene)==30 and stock(scene,"wood")==3,"repair baseline")
	var repaired:=false
	for i in range(180):
		ticks(scene,6)
		if hp(scene)==80:
			repaired=true
			break
	check(repaired and stock(scene,"wood")==1,"two autonomous repairs with actual materials")
	var sim: RefCounted=scene.simulation()
	var outside:=false
	var returned:=false
	var scouting: Dictionary={}
	for i in range(400):
		var origin: Vector2i=sim.registry.actor_view(worker)["pixel"]
		ticks(scene,6)
		var next: Vector2i=sim.registry.actor_view(worker)["pixel"]
		var mode: String=sim.npc_scouting(worker)
		if mode in ["scout","return"]:
			check(origin==next or (origin.distance_squared_to(next)<=64 and scene.get("_shelter").can_step(origin,next-origin,0)),"scout movement is legal")
		if mode in ["scout","observe"] and not scene.get("_bases").worker_inside(1,worker):
			outside=true
			if scouting.is_empty():
				scouting=scene.capture_play_state()
		if outside and scene.get("_bases").worker_inside(1,worker):
			returned=true
			break
	check(outside and returned,"idle NPC scouts outside and returns")
	if not scouting.is_empty():
		check(thaw(scene,scouting),"restore during scout")
		ticks(scene,36)
		var next_state: Dictionary=scene.capture_play_state()
		check(thaw(scene,scouting),"restore same scout")
		ticks(scene,36)
		check(scene.capture_play_state()==next_state,"deterministic exploration replay")
		check(thaw(scene,scouting),"restore before danger")
		sim=scene.simulation()
		var at: Vector2i=sim.registry.actor_view(worker)["pixel"]
		var enemy: int=sim.registry.spawn_at(at+Vector2i(8,0))
		check(enemy>0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480),"nearby threat")
		ticks(scene,6)
		check(sim.npc_scouting(worker).is_empty(),"danger interrupts scouting")
	scene.queue_free()
	await process_frame
	print("AUTO RESIDENT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
