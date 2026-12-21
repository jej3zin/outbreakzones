extends "res://tests/test_auto_resident.gd"
const ScoutCodec = preload("res://shelter/scout_memory_codec.gd")
const Memory = preload("res://shelter/scout_memory.gd")
const C := Vector3i(6,1,0)

func discovery_fixture() -> Node:
	var scene=Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var clock: RefCounted=scene.simulation().clock
	check(clock.restore({"schema":1,"day_index":10,"tick_of_day":clock.tick_of_day()}),"clock")
	check(scene._enable_shelter(),"shelter")
	var actors: RefCounted=scene.simulation().registry
	for id in range(2,10):
		actors.mark_dead(id)
	check(walk_player(scene,Vector2i(208,32)) and scene.get("_bases").create_base(Rect2i(6,0,4,2))==1,"distant claim")
	worker=actors.spawn_at(Vector2i(304,32))
	stranger=actors.spawn_at(Vector2i(344,32))
	check(worker>0 and stranger>0,"resident and separated stranger")
	return scene

func known(scene: Node,source_id: int) -> bool:
	for row in scene.get("_maintenance").scout_memory_checkpoint():
		if row["worker"]==worker and row["kind"]==Memory.SOURCE and row["value"]==source_id:
			return true
	return false

func _run() -> void:
	var scene:=discovery_fixture()
	# F7 chooses the closest person within selection radius: move next to worker,
	# still within the claim, but not within sight of the remote source.
	check(walk_player(scene,Vector2i(288,32)),"player near resident")
	var maint: RefCounted=scene.get("_maintenance")
	var sim: RefCounted=scene.simulation()
	check(not sim.registry.can_sense(sim.registry.actor_view(worker)["pixel"],0,Vector2i(96,80),0,192),"source initially out of sight")
	check(maint.scout_memory_checkpoint().is_empty() and enroll(scene,C),"unexplored start and F8")
	var legacy: Dictionary=scene.capture_play_state()
	check(legacy.get("schema")==26,"no invented memory on enrollment")
	var discovered:=false
	for i in range(1000):
		ticks(scene,6)
		if known(scene,3):
			discovered=true
			break
	check(discovered,"actual discovery of source during autonomous movement")
	if not discovered:
		print("DISCOVERY TRACE ",maint.scout_memory_checkpoint(),sim.registry.actor_view(worker))
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var summary: Dictionary=maint.scout_memory_summary(worker)
	check(summary["visited"]>1 and summary["sources"]>=1 and maint.scout_memory_summary(stranger)=={"visited":0,"sources":0,"danger":0},"individual knowledge only")
	var learned: Dictionary=scene.capture_play_state()
	check(learned.get("schema")==27 and learned["world"].get("schema")==26,"memory envelope")
	var raw:=ScoutCodec.encode(learned,1)
	check(not raw.is_empty() and ScoutCodec.decode(raw,1).get("state")==learned,"binary roundtrip")
	check(AutoCodec.decode(raw,1).get("status")=="incompatible","previous reader")
	if raw.size()>24:
		raw[16]^=1
		check(ScoutCodec.decode(raw,1).get("status")=="corrupt","digest")
	for mutation in ["player","unknown","future","kind","pixel","duplicate","source"]:
		var bad:=learned.duplicate(true)
		match mutation:
			"player": bad["memory"][0]["worker"]=1
			"unknown": bad["memory"][0]["worker"]=999
			"future": bad["memory"][0]["tick"]=999999999999999
			"kind": bad["memory"][0]["kind"]=4
			"pixel": bad["memory"][0]["pixel"]=Vector2i(999999,999999)
			"duplicate": bad["memory"].insert(0,bad["memory"][0].duplicate())
			"source":
				for r in bad["memory"]:
					if r["kind"]==Memory.SOURCE:
						r["pixel"]+=Vector2i(1,0)
						break
		check(ScoutCodec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==learned,"atomic rejection "+mutation)
	var dir:=ProjectSettings.globalize_path("user://oz-memory-test-%d"%OS.get_process_id())
	var store:=Store.new(dir,ScoutCodec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==learned,"F5")
	ticks(scene,36)
	var next: Dictionary=scene.capture_play_state()
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==learned,"F9")
	ticks(scene,36)
	check(scene.capture_play_state()==next,"deterministic replay")
	check(thaw(scene,learned),"load for danger")
	maint=scene.get("_maintenance")
	sim=scene.simulation()
	var at: Vector2i=sim.registry.actor_view(worker)["pixel"]
	var enemy: int=sim.registry.spawn_at(at+Vector2i(8,0))
	if enemy==0: enemy=sim.registry.spawn_at(at+Vector2i(0,8))
	check(enemy>0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480),"real perceived enemy")
	ticks(scene,6)
	check(maint.scout_memory_summary(worker)["danger"]>0 and sim.npc_scouting(worker).is_empty(),"detected danger interrupts scout and is remembered")
	check(maint.scout_memory_summary(stranger)["danger"]==0,"not shared magically")
	check(thaw(scene,learned),"load before pause")
	maint=scene.get("_maintenance")
	var before: Array=maint.scout_memory_checkpoint()
	check(scene._shelter_command(KEY_F6,C) and scene._shelter_command(KEY_F4,C),"pause")
	ticks(scene,120)
	check(maint.scout_memory_checkpoint()==before,"pause preserves memory without new observations")
	check(thaw(scene,legacy) and scene.get("_maintenance").scout_memory_checkpoint().is_empty(),"legacy save without invented knowledge")
	scene.queue_free()
	await process_frame
	# A fed resident physically surveys multiple distinct waypoints over time.
	# Used routes are remembered and subsequent outward cycles favor new ground.
	scene=repair_fixture()
	check(enroll(scene,BARRIER),"rural exploration enrollment")
	var destinations: Dictionary={}
	var visited_outside:=false
	for i in range(520):
		ticks(scene,6)
		maint=scene.get("_maintenance")
		for row in maint.scout_memory_checkpoint():
			if row["kind"]==Memory.GOAL and row["worker"]==worker:
				destinations[row["pixel"]]=true
			if row["kind"]==Memory.VISIT and row["worker"]==worker and not scene.get("_bases").base_view(1)["bounds"].has_point(Vector2i(floori(float(row["pixel"].x)/32),floori(float(row["pixel"].y)/32))):
				visited_outside=true
		if destinations.size()>=3 and visited_outside:
			break
	check(destinations.size()>=3 and visited_outside,"multiple unexplored destinations and actual external visits")
	# Pure domain bounds and safety aging; not a gameplay credit.
	var m:=Memory.new()
	for i in range(80):
		m.visit(worker,Vector2i(-1920+i*32,-32),i)
	check(m.summary(worker,80)["visited"]==64,"bounded visit eviction")
	m.danger(worker,Vector2i(32,32),80)
	check(m.risky(worker,Vector2i(40,32),81) and not m.risky(worker,Vector2i(40,32),80+Memory.DANGER_TICKS+1),"danger ages out")
	scene.queue_free()
	await process_frame
	print("SCOUT MEMORY: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
