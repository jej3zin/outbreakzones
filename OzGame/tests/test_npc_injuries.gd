extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/npc_injury_codec.gd")
const Previous = preload("res://shelter/npc_rest_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Wounds = preload("res://survival/npc_injuries.gd")
const Injuries = preload("res://survival/injuries.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Clock = preload("res://core/world_clock.gd")
const Civil = preload("res://shelter/companion.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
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

func party_add(scene: Node,id: int) -> void:
	var civil := Civil.new()
	civil.set_order(id,Civil.Mode.WAIT)
	scene.get("_escort").add(civil)

func fixture() -> Node:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene._enable_shelter(),"enable shelter")
	for id in range(2,10):
		scene.simulation().registry.mark_dead(id)
	return scene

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

func cache_count(scene: Node,id: int,item: String) -> int:
	for row in scene.get("_survival").snapshot()["supplies"]["containers"]:
		if row["id"] == id:
			return row["inventory"]["counts"].get(item,0)
	return -1

func injure(scene: Node,id: int,count: int,kill_enemy: bool = true) -> int:
	var actors: RefCounted = scene.simulation().registry
	var at: Vector2i = actors.actor_view(id)["pixel"]
	var z: int = actors.spawn_at(at+Vector2i(4,0))
	if z <= 0 or not actors.expose(z) or not actors.advance_ticks(480):
		return 0
	for i in range(count):
		if not actors.attack(z,id) or not actors.advance_ticks(60):
			return 0
	if kill_enemy:
		actors.mark_dead(z)
	return z

func unit() -> void:
	var actors := Registry.new()
	var clock := Clock.new()
	var wounds := Wounds.new()
	check(actors.configure([1,1,1,1],10000,1) and actors.configure_combat(12,20,10,1),"unit combat")
	var player := actors.spawn_at(Vector2i(32,32))
	var patient := actors.spawn_at(Vector2i(40,32))
	var enemy := actors.spawn_at(Vector2i(44,32))
	check(actors.bind_player(player) and actors.sync_active(Vector2i.ZERO) and wounds.configure(clock,actors),"wound model attached")
	check(not wounds.used() and wounds.checkpoint()["records"].is_empty(),"initially no historical injury")
	check(actors.expose(enemy) and actors.advance_ticks(4) and actors.attack(enemy,patient),"real hit")
	check(wounds.used() and wounds.view(patient) == {"burden":10*Injuries.UNIT,"bleeding":2,"remainder":0,"severity":2},"shared wound severity")
	check(actors.actor_view(patient)["health"] == 90,"no repeated immediate damage")
	check(not actors.apply_survival_damage(patient,1) and not actors.apply_npc_injury_damage(player,1) and not actors.apply_npc_injury_damage(enemy,1),"HP authority side gates")
	check(clock.advance_ticks(299) and wounds.advance() and wounds.view(patient)["remainder"] == 598 and actors.actor_view(patient)["health"] == 90,"fractional bleeding")
	check(clock.advance_ticks(1) and wounds.advance() and actors.actor_view(patient)["health"] == 89 and wounds.view(patient)["burden"] == 10*Injuries.UNIT,"exact bleed tick no recursive wound")
	var before: Dictionary = wounds.checkpoint()
	check(wounds.advance() and wounds.checkpoint() == before,"no time replay")
	clock.set_paused(true)
	check(clock.advance_ticks(300) and wounds.advance() and not wounds.treat(patient,func(): return true) and wounds.checkpoint() == before,"pause")
	clock.set_paused(false)
	check(not wounds.treat(patient,func(): return false) and wounds.checkpoint() == before,"failed debit atomic")
	check(wounds.treat(patient,func(): return true) and wounds.view(patient)["bleeding"] == 0 and actors.actor_view(patient)["health"] == 89,"bandage stops bleeding, no HP credit")
	check(not wounds.treat(patient,func(): return true),"no repeat treatment")
	check(clock.advance_ticks(600) and wounds.advance() and actors.actor_view(patient)["health"] == 89,"treated bleed stops exactly")
	wounds.recover(patient,6)
	check(wounds.view(patient)["burden"] == 10*Injuries.UNIT-6,"shared burden recovery rate")
	check(actors.advance_ticks(1) and actors.attack(enemy,patient) and wounds.view(patient)["bleeding"] == 2,"new hit reopens wound")
	check(actors.advance_ticks(1) and actors.attack(enemy,player) and wounds.view(player).is_empty(),"player medical domain untouched")
	# Inactive wound progresses and eventually kills. No offscreen care.
	check(actors.sync_active(Vector2i(3,3)) and clock.advance_ticks(300) and wounds.advance() and actors.actor_view(patient)["health"] == 78,"offscreen bleeding")
	check(clock.advance_ticks(30000) and wounds.advance() and actors.actor_view(patient)["state"] == Registry.State.DEAD and wounds.view(patient).is_empty() and wounds.used(),"offscreen death terminal, no schema downgrade")

func _run() -> void:
	unit()
	var scene := fixture()
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var survival: RefCounted = scene.get("_survival")
	check(survival.take(1,"bandage",2) and cache_count(scene,1,"bandage")==1,"player takes two, cache retains last bandage")
	var helper: int = actors.spawn_at(Vector2i(40,32))
	var patient: int = actors.spawn_at(Vector2i(36,32))
	party_add(scene,helper)
	party_add(scene,patient)
	ticks(scene,6)
	var legacy: Dictionary = scene.capture_play_state()
	check(legacy.get("schema") == 20 and not Codec.encode(legacy,1).is_empty(),"legacy world not upgraded without real wound")
	var pack: Dictionary = survival.status_view()["pack"]
	check(injure(scene,patient,2)>0 and sim.npc_injury_view(patient)["bleeding"]==2,"real NPC wounds signal")
	var first: Dictionary = scene.capture_play_state()
	check(first.get("schema") == Codec.SCHEMA and first["injuries"]["records"].size()==1,"schema 22 activated")
	if first.get("schema") != Codec.SCHEMA:
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var raw := Codec.encode(first,2)
	check(not raw.is_empty() and Codec.decode(raw,2).get("state")==first,"binary schema 22 round trip")
	check(Previous.decode(raw,2).get("status")=="incompatible","R4 reader rejects R5b")
	var bad_raw := raw.duplicate()
	bad_raw[16] ^= 1
	check(Codec.decode(bad_raw,2).get("status")=="corrupt","digest")
	var malformed := raw.slice(0,raw.size()-Codec.DIGEST_SIZE)
	malformed.encode_s32(16,Registry.MAX_ENTITIES+1)
	malformed.append_array(Legacy.digest(malformed))
	check(Codec.decode(malformed,2).get("status")=="corrupt","bounded count with valid digest")
	for mutation in ["id","player","duplicate","tick","burden","bleeding","remainder","nested","float","treated_remainder"]:
		var bad := first.duplicate(true)
		var row: Dictionary = bad["injuries"]["records"][0]
		match mutation:
			"id": row["id"]=999
			"player": row["id"]=1
			"duplicate": bad["injuries"]["records"].append(row.duplicate())
			"tick": bad["injuries"]["tick"]+=1
			"burden": row["burden"]=Injuries.MAX_BURDEN
			"bleeding": row["bleeding"]=3
			"remainder": row["remainder"]=Injuries.UNIT
			"nested": bad["world"]["schema"]=19
			"float": row["burden"]=float(row["burden"])
			"treated_remainder":
				row["bleeding"]=0
				row["remainder"]=1
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==first,"invalid save rejected atomically: "+mutation)
	var dir := ProjectSettings.globalize_path("user://oz-npc-injury-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var prior := Store.new(dir,Previous)
	check(prior.save(legacy).get("generation")==1,"old generation")
	var store := Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("generation")==2 and store.load_latest().get("state")==first,"actual F5 save of wound")
	var hp: int = actors.actor_view(patient)["health"]
	var helper_pos: Vector2i = actors.actor_view(helper)["pixel"]
	ticks(scene,6)
	check(sim.npc_medical_actions().get(helper)==patient,"group helper autonomously treats companion")
	check(sim.npc_injury_view(patient)["bleeding"]==0 and sim.npc_injury_view(patient)["burden"]==20*Injuries.UNIT and actors.actor_view(patient)["health"]==hp,"actual treatment stops bleeding without restoring HP")
	check(cache_count(scene,1,"bandage")==0 and survival.status_view()["pack"]==pack,"last cache bandage consumed, player's two untouched")
	check(actors.actor_view(helper)["pixel"]==helper_pos and scene.get("_escort").members[helper].mode==Civil.Mode.WAIT,"medical action does not change order")
	var treated: Dictionary = scene.capture_play_state()
	check(treated["injuries"]["records"][0]["bleeding"]==0,"treated record persisted")
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state()==first and scene.simulation().npc_medical_actions().is_empty(),"F9 restores untreated wound, not an action")
	ticks(scene,6)
	check(scene.capture_play_state()==treated,"F5/F9 deterministic treatment")
	ticks(scene,6)
	check(scene.simulation().npc_medical_actions().is_empty() and cache_count(scene,1,"bandage")==0,"no repeated debit")
	sim = scene.simulation()
	actors = sim.registry
	check(injure(scene,patient,1)>0,"new actual hit after treatment")
	var wounded_hp: int = actors.actor_view(patient)["health"]
	ticks(scene,210)
	check(sim.npc_injury_view(patient)["bleeding"]==3 and actors.actor_view(patient)["health"]==wounded_hp-1,"empty supplies, untreated severe wound ages")
	check(scene.get("_survival").status_view()["pack"]==pack,"no magical medicine or player pack theft")
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	# Community: no stock access until a physical route reaches the base point.
	scene = fixture()
	sim = scene.simulation()
	actors = sim.registry
	survival = scene.get("_survival")
	var bases: RefCounted = scene.get("_bases")
	var upkeep: RefCounted = scene.get("_maintenance")
	var board: RefCounted = scene.get("_agriculture").planting_orders()
	check(survival.take(1,"bandage",3) and walk_player(scene,Vector2i(96,32)) and bases.create_base(Rect2i(2,0,7,4))==1 and survival.transfer_base_stock(1,"bandage",1,true),"real base bandage")
	patient = actors.spawn_at(Vector2i(96,32))
	check(board.enroll(1,patient),"resident enrolled")
	ticks(scene,6)
	check(injure(scene,patient,1)>0,"resident bleeding")
	var sources: Array = upkeep.medical_sources(1,patient)
	check(not sources.is_empty() and not upkeep.medical_access(1,patient,sources[0]) and not upkeep.consume_medical_bandage(1,patient,patient,sources[0]),"remote debit refused")
	var pos: Vector2i = actors.actor_view(patient)["pixel"]
	ticks(scene,6)
	var next: Vector2i = actors.actor_view(patient)["pixel"]
	check(pos!=next and pos.distance_squared_to(next)<=64 and scene.get("_shelter").can_step(pos,next-pos,0) and upkeep.stock_view(1)["counts"].get("bandage",0)==1,"physically approaches medical source, no remote use")
	var arrived := false
	for i in range(40):
		ticks(scene,6)
		if sim.npc_injury_view(patient).get("bleeding",0)==0:
			arrived=true
			break
	check(arrived and upkeep.stock_view(1)["counts"].get("bandage",0)==0 and sim.npc_medical_actions().get(patient)==patient,"resident self-treats after real walk")
	check(survival.status_view()["pack"]["counts"].get("bandage",0)==2,"base debit isolated")
	# Remove all wounded NPC records via death; schema stays upgraded.
	check(actors.mark_dead(patient),"terminal wound patient")
	ticks(scene,6)
	var terminal: Dictionary = scene.capture_play_state()
	check(terminal.get("schema")==Codec.SCHEMA and terminal["injuries"]["records"].is_empty() and not Codec.encode(terminal,3).is_empty(),"terminal records pruned, schema remains 22")
	scene.queue_free()
	await process_frame
	# Group member standing next to an infected cannot treat, even with stock.
	scene = fixture()
	sim = scene.simulation()
	actors = sim.registry
	helper = actors.spawn_at(Vector2i(40,32))
	patient = actors.spawn_at(Vector2i(36,32))
	party_add(scene,helper)
	party_add(scene,patient)
	ticks(scene,6)
	var z := injure(scene,patient,1,false)
	check(z>0,"live infection near medicine")
	ticks(scene,6)
	check(sim.npc_injury_view(patient).get("bleeding",0)>0 and sim.npc_medical_actions().is_empty() and cache_count(scene,1,"bandage")==3,"danger prevents real debit")
	check(actors.mark_dead(z),"threat gone")
	ticks(scene,6)
	check(sim.npc_injury_view(patient).get("bleeding",0)==0 and cache_count(scene,1,"bandage")<3,"safe care resumes")
	scene.queue_free()
	await process_frame
	# One shared last bandage: most severe patient wins; outsider cannot use it.
	scene = fixture()
	sim = scene.simulation()
	actors = sim.registry
	survival = scene.get("_survival")
	check(survival.take(1,"bandage",2),"one shared emergency bandage")
	helper=actors.spawn_at(Vector2i(40,32))
	var mild: int=actors.spawn_at(Vector2i(36,32))
	var severe: int=actors.spawn_at(Vector2i(42,32))
	var stranger: int=actors.spawn_at(Vector2i(34,36))
	party_add(scene,helper)
	party_add(scene,mild)
	party_add(scene,severe)
	ticks(scene,6)
	check(injure(scene,mild,1)>0 and injure(scene,severe,3)>0 and injure(scene,stranger,5)>0,"competing wounded, stranger even worse")
	check(not sim._npc_medical_related(helper,stranger,0),"unrelated NPC excluded")
	ticks(scene,6)
	check(sim.npc_medical_actions().get(helper)==severe and sim.npc_injury_view(severe)["bleeding"]==0 and sim.npc_injury_view(mild)["bleeding"]>0 and sim.npc_injury_view(stranger)["bleeding"]>0,"triage priority with one paid bandage")
	check(cache_count(scene,1,"bandage")==0,"resource not duplicated")
	scene.queue_free()
	await process_frame
	# Covered stationary recovery of wound burden, not HP.
	scene = fixture()
	sim = scene.simulation()
	actors = sim.registry
	survival = scene.get("_survival")
	bases = scene.get("_bases")
	board = scene.get("_agriculture").planting_orders()
	check(survival.take(1,"bandage",1) and bases.create_base(Rect2i(0,0,12,12))==1 and survival.transfer_base_stock(1,"bandage",1,true),"covered base")
	patient = actors.spawn_at(Vector2i(208,208))
	check(patient>0 and board.enroll(1,patient),"resident under roof")
	ticks(scene,6)
	check(injure(scene,patient,1)>0,"covered injury")
	ticks(scene,6)
	var rest: Dictionary = scene.capture_play_state()
	check(rest.get("schema")==22 and sim.npc_injury_view(patient).get("bleeding",1)==0,"covered treatment")
	if rest.get("schema")==22:
		for row in rest["world"]["npc"]["records"]:
			if row["id"]==patient:
				row["energy"]=P.LIMIT/5
				row["intent"]=Priority.Intent.REST
		check(scene.restore_play_state(rest),"exhausted treated patient")
		scene.get_node("Actors/Player").set_physics_process(false)
		sim=scene.simulation()
		var burden: int=sim.npc_injury_view(patient)["burden"]
		hp=sim.registry.actor_view(patient)["health"]
		ticks(scene,6)
		check(sim.npc_is_resting(patient) and sim.npc_injury_view(patient)["burden"]==burden,"first sleep sample no free recovery")
		ticks(scene,6)
		check(sim.npc_injury_view(patient)["burden"]==burden-6 and sim.registry.actor_view(patient)["health"]==hp,"complete stationary sleep reduces burden only")
		var sleeping: Dictionary=scene.capture_play_state()
		check(sleeping.get("schema")==22 and sleeping["world"].get("schema")==21 and Codec.decode(Codec.encode(sleeping,1),1).get("state")==sleeping,"schema 22 wraps actual schema 21 rest")
	scene.queue_free()
	await process_frame
	print("C02C NPC INJURIES: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
