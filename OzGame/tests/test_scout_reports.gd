extends "res://tests/test_scout_memory.gd"
const Reports = preload("res://shelter/scout_report_codec.gd")
const Expedition = preload("res://shelter/expedition_codec.gd")
const Route = preload("res://shelter/ration_route.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
var listener:=0
var witness_pos:=Vector2i.ZERO
var observed_source: Dictionary={}
var observed_danger: Dictionary={}

func direct(scene: Node,id: int,kind: int,value: int=0) -> Dictionary:
	for row in scene.get("_maintenance").scout_memory_checkpoint():
		if row["worker"]==id and row["kind"]==kind and row["value"]==value:
			return row
	return {}

func reported(scene: Node,id: int,kind: int,value: int=0) -> Dictionary:
	for row in scene.get("_maintenance").scout_report_checkpoint():
		if row["worker"]==id and row["kind"]==kind and row["value"]==value:
			return row
	return {}

# Fixture positioning uses the real legal path and movement gate. No reports,
# visits, stock, actor position or discoveries are injected into the runtime.
func walk_npc(scene: Node,id: int,target: Vector2i) -> bool:
	var actors: RefCounted=scene.simulation().registry
	var territory: Rect2i=scene.get("_bases").base_view(1)["bounds"]
	for i in range(300):
		var pos: Vector2i=actors.actor_view(id)["pixel"]
		if pos==target:
			return true
		var path:=Route.next_step(scene.get("_shelter"),scene.get("_bases"),1,territory,pos,target,false,0,false,Route.EXPEDITION_MARGIN)
		if path.get("status")!="walking" or not actors.move_step(id,path["delta"]):
			return false
	return false

func setup_reports() -> Node:
	var scene:=discovery_fixture()
	check(walk_player(scene,Vector2i(288,32)) and enroll(scene,C),"original eyewitness enrolled via normal commands")
	var sim: RefCounted=scene.simulation()
	var maint: RefCounted=scene.get("_maintenance")
	for i in range(1000):
		ticks(scene,6)
		if known(scene,3):
			break
	observed_source=direct(scene,worker,Memory.SOURCE,3)
	check(not observed_source.is_empty(),"real autonomous discovery of source 3")
	if observed_source.is_empty():
		return scene
	witness_pos=sim.registry.actor_view(worker)["pixel"]
	# A genuine, visible threat is introduced only in the isolated fixture.
	var enemy: int=sim.registry.spawn_at(witness_pos+Vector2i(8,0))
	if enemy==0:
		enemy=sim.registry.spawn_at(witness_pos+Vector2i(0,8))
	check(enemy>0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480),"real threat for witness")
	maint.scout_observe_danger(1,worker,enemy)
	observed_danger=direct(scene,worker,Memory.DANGER)
	check(not observed_danger.is_empty(),"perceived danger recorded")
	check(sim.registry.mark_dead(enemy),"fixture threat removed, historical observation remains")
	check(walk_npc(scene,worker,Vector2i(288,32)),"witness physically walks home")
	listener=sim.registry.spawn_at(Vector2i(304,32))
	check(listener>0 and listener!=worker and scene.get("_bases").worker_inside(1,listener),"listener inside base")
	check(not sim.registry.can_sense(Vector2i(304,32),0,observed_source["pixel"],0,192),"listener cannot see discovered source")
	check(maint.scout_exchange(1,worker,listener)==0 and maint.scout_report_checkpoint().is_empty(),"no exchange with unlinked civilian")
	if not scene.get("_community_open"):
		check(scene._shelter_command(KEY_F6,C),"open panel")
	check(scene._shelter_command(KEY_F7,C) and scene.get("_worker")==listener and scene._shelter_command(KEY_F8,C),"listener enrolled via F7/F8")
	check(maint.scout_report_checkpoint().is_empty(),"enrollment does not create reports")
	return scene

func wait_report(scene: Node,cycles: int=90) -> bool:
	for i in range(cycles):
		ticks(scene,6)
		if not reported(scene,listener,Memory.SOURCE,3).is_empty() and not reported(scene,listener,Memory.DANGER).is_empty():
			return true
	return false

func model_tests() -> void:
	var m:=Memory.new()
	var p:=Vector2i(64,32)
	var risk:=Vector2i(96,32)
	m.visit(10,p,4)
	m.goal(10,p,1,5)
	m.source(10,p,3,1,10)
	m.danger(10,risk,11)
	check(m.transmit(10,11,20)==2,"direct danger and source transfer")
	check(m.last_visit(11,p)==-1 and m.planned(11).is_empty(),"reports never grant visits or goals")
	check(m.remembered(11,20).size()==1 and m.risky(11,risk,20),"reported hints affect normal planner")
	var before:=m.report_checkpoint()
	check(m.transmit(10,11,21)==0 and m.report_checkpoint()==before,"repeated contact cannot refresh observations")
	check(m.transmit(11,12,22)==0 and m.report_summary(12,22)=={"sources":0,"danger":0},"no relay as eyewitness")
	check(before[0]["sender"]==10 and before[0]["received"]==20 and before[0]["tick"]==11,"original tick and reporter")
	check(not m.risky(11,risk,11+Memory.DANGER_TICKS+1) and m.remembered(11,10+Memory.SOURCE_TICKS+1).is_empty(),"report expires at observation time")
	m.source(11,p,3,2,25)
	check(m.report_summary(11,25)["sources"]==0 and m.remembered(11,25)[0]["mask"]==2,"newer direct observation supersedes report")
	m.source(10,p,3,0,26)
	check(m.transmit(10,11,27)==1 and m.remembered(11,27).is_empty(),"newer empty-source report suppresses stale positive memory")
	m.source(11,p,3,4,28)
	check(m.transmit(10,11,29)==0 and m.remembered(11,29)[0]["mask"]==4,"old report cannot override newer direct knowledge")
	m.clear()
	for i in range(10):
		m.danger(10,Vector2i(32*i,0),i)
	check(m.transmit(10,11,20)==4 and m.transmit(10,11,21)==4 and m.transmit(10,11,22)==2,"bounded batch, subsequent contact shares remaining")
	for i in range(10,30):
		m.danger(10,Vector2i(32*i,0),i)
	for i in range(8):
		m.transmit(10,11,40+i)
	check(m.report_summary(11,50)["danger"]==16,"reported danger capacity")
	var latest:=m.report_checkpoint()
	check(latest[0]["tick"]>=14,"older reports evicted first")
	m.clear()
	check(m.report_checkpoint().is_empty(),"clear resets reports")

func barrier_contact_test(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var maint: RefCounted=scene.get("_maintenance")
	check(enroll(scene,BARRIER),"barrier fixture enrollment")
	check(walk_npc(scene,worker,Vector2i(336,88)),"witness walks to one side of actual barricade")
	var other: int=sim.registry.spawn_at(Vector2i(336,136))
	check(other>0 and scene.get("_bases").worker_inside(1,other),"listener on other side inside claim")
	check(scene._shelter_command(KEY_F7,BARRIER) and scene.get("_worker")==other and scene._shelter_command(KEY_F8,BARRIER),"other side listener enrolled")
	var enemy: int=sim.registry.spawn_at(Vector2i(344,88))
	check(enemy>0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480),"actual sensed danger on witness side")
	maint.scout_observe_danger(1,worker,enemy)
	check(not direct(scene,worker,Memory.DANGER).is_empty() and sim.registry.mark_dead(enemy),"witness has direct hazard record")
	check(not sim.registry.can_sense(Vector2i(336,88),0,Vector2i(336,136),0,Maintenance.REPORT_REACH),"closed structure blocks sight within contact range")
	check(maint.scout_exchange(1,worker,other)==0 and maint.scout_report_checkpoint().is_empty(),"no conversation through closed barricade")
	check(scene.get("_shelter").damage_structure(BARRIER,1000),"fixture removes obstruction")
	check(maint.scout_exchange(1,worker,other)>0 and not reported(scene,other,Memory.DANGER).is_empty(),"same physical contact works after obstruction removed")

func _run() -> void:
	model_tests()
	var scene:=setup_reports()
	if failures>0:
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var sim: RefCounted=scene.simulation()
	var maint: RefCounted=scene.get("_maintenance")
	var base: Dictionary=scene.capture_play_state()
	check(base.get("schema") in [27,28],"older schema remains when no reports")
	check(walk_npc(scene,listener,Vector2i(208,32)) and maint.scout_exchange(1,worker,listener)==0,"no exchange at excessive distance")
	check(thaw(scene,base),"restore before contact")
	maint=scene.get("_maintenance")
	sim=scene.simulation()
	check(sim.registry.set_threat(listener,true) and maint.scout_exchange(1,worker,listener)==0,"fleeing resident cannot communicate")
	check(thaw(scene,base),"restore for actual exchange")
	maint=scene.get("_maintenance")
	sim=scene.simulation()
	check(scene._shelter_command(KEY_F6,C) and scene._shelter_command(KEY_F4,C) and maint.scout_exchange(1,worker,listener)==0,"F4 pause prevents new reports")
	check(thaw(scene,base),"restore unpaused")
	maint=scene.get("_maintenance")
	sim=scene.simulation()
	check(sim.registry.sync_active(Vector2i(-4,-4)) and maint.scout_exchange(1,worker,listener)==0,"inactive residents cannot communicate")
	check(thaw(scene,base),"restore active region")
	maint=scene.get("_maintenance")
	sim=scene.simulation()
	check(wait_report(scene),"normal runtime automatically exchanges after physical meeting")
	var rs:=reported(scene,listener,Memory.SOURCE,3)
	var rd:=reported(scene,listener,Memory.DANGER)
	if rs.is_empty() or rd.is_empty():
		print("REPORT TRACE ",maint.scout_memory_checkpoint()," reports ",maint.scout_report_checkpoint()," actors ",sim.registry.actor_view(worker),sim.registry.actor_view(listener)," needs ",sim.npc_needs_view(listener))
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var actual_source:=direct(scene,worker,Memory.SOURCE,3)
	check(rs["sender"]==worker and rs["tick"]==actual_source["tick"] and rs["tick"]>=observed_source["tick"] and rs["received"]>=rs["tick"],"source eyewitness provenance survives real exchange")
	check(rd["sender"]==worker and rd["tick"]==observed_danger["tick"] and rd["pixel"]==observed_danger["pixel"],"danger eyewitness provenance survives")
	check(direct(scene,listener,Memory.SOURCE,3).is_empty(),"source is reported, not directly perceived")
	check(maint.scout_known_risk(listener,rd["pixel"]),"reported danger consulted by navigation")
	var report_hint:=false
	for row in maint.scout_known_sources(listener):
		if row["value"]==3 and row.get("sender")==worker:
			report_hint=true
	check(report_hint,"reported source consulted as route hint")
	check(maint.scout_report_summary(stranger)=={"sources":0,"danger":0},"unlinked outsider never receives reports")
	var learned: Dictionary=scene.capture_play_state()
	check(learned.get("schema")==29 and learned["world"].get("schema") in [27,28],"new bounded schema")
	var raw:=Reports.encode(learned,1)
	check(not raw.is_empty() and Reports.decode(raw,1).get("state")==learned,"binary roundtrip")
	check(Expedition.decode(raw,1).get("status")=="incompatible","legacy reader rejects new schema")
	if raw.size()>24:
		raw[16]^=1
		check(Reports.decode(raw,1).get("status")=="corrupt","tamper rejected")
	for mutation in ["worker","sender","self","kind","future","received","old","mask","pixel","duplicate","ordering"]:
		var bad:=learned.duplicate(true)
		var row: Dictionary=bad["reports"][0]
		match mutation:
			"worker": row["worker"]=1
			"sender": row["sender"]=9999
			"self": row["sender"]=row["worker"]
			"kind": row["kind"]=Memory.VISIT
			"future": row["tick"]=99999999999999
			"received": row["received"]=row["tick"]-1
			"old": row["tick"]=0
			"mask": row["mask"]=9999
			"pixel": row["pixel"]=Vector2i(999999,999999)
			"duplicate": bad["reports"].insert(0,row.duplicate())
			"ordering": bad["reports"].reverse()
		check(Reports.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==learned,"atomic rejection: "+mutation)
	var dir:=ProjectSettings.globalize_path("user://oz-report-test-%d"%OS.get_process_id())
	var store:=Store.new(dir,Reports)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state")==learned,"F5 reports")
	ticks(scene,120)
	var later: Dictionary=scene.capture_play_state()
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==learned,"F9 restores reports")
	ticks(scene,120)
	check(scene.capture_play_state()==later,"deterministic report scheduling")
	check(thaw(scene,learned),"restore to paused contact")
	maint=scene.get("_maintenance")
	check(scene._shelter_command(KEY_F6,C) and scene._shelter_command(KEY_F4,C),"pause after report")
	var remembered: Array=maint.scout_report_checkpoint()
	ticks(scene,120)
	check(maint.scout_report_checkpoint()==remembered,"pause preserves reports")
	check(thaw(scene,base) and scene.get("_maintenance").scout_report_checkpoint().is_empty(),"legacy R7c save contains no invented reports")
	scene.queue_free()
	await process_frame
	scene=repair_fixture()
	barrier_contact_test(scene)
	scene.queue_free()
	await process_frame
	print("SCOUT REPORTS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
