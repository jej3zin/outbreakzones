extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://living/social_codec.gd")
const LegacyLiving = preload("res://living/living_codec.gd")
const Social = preload("res://living/social_state.gd")
const Digest = preload("res://outbreak/checkpoint_codec.gd")
const Previous = preload("res://shelter/expedition_codec.gd")
const Reports = preload("res://shelter/scout_report_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Session = preload("res://survival/session.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Placement = preload("res://shelter/placement.gd")
const Calendar = preload("res://world/calendar.gd")
const Clock = preload("res://core/world_clock.gd")
var checks := 0
var fails := 0
var migration_samples: Array[int]=[]

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func freeze(scene: Node) -> void:
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	for i in range(512):
		var origin: Vector2i = actors.actor_view(1)["pixel"]
		if origin == target:
			return true
		var diff := target-origin
		var step := Vector2i(clampi(diff.x,-8,8),0) if diff.x != 0 else Vector2i(0,clampi(diff.y,-8,8))
		if not actors.sync_player_position(origin+step,0):
			return false
	return false

func coarse_ticks(sim: RefCounted,survival: RefCounted,center: Vector2i,count: int) -> bool:
	for i in range(count):
		if not sim.tick_survival(center,survival,Session.Activity.REST,true,false,false):
			return false
	return true

func test_farming(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var farm: RefCounted = scene.get("_agriculture")
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var actor: RefCounted = sim.registry
	var cell := Vector3i(29,19,0)
	check(farm.auto_cell_count(2) == 1 and farm.plot_view(cell).is_empty(),"new eastern farm plan, no free planted crop")
	check(walk_to(actor,Vector2i(48,48)) and walk_to(actor,Vector2i(-2000,48)) and walk_to(actor,Vector2i(-2000,-2000)),"player travels away on roads")
	scene.get_node("Actors/Player").position = Vector2(actor.actor_view(1)["pixel"])
	check(actor.sync_active(Vector2i(-4,-4)) and actor.outside_active_region(15),"farm is genuinely outside streaming")
	var jobs: Array = farm.auto_jobs(2,15,{},true)
	check(jobs.size() == 1 and jobs[0]["kind"] == Farm.AutoJob.PLANT,"remote authorized planting")
	if jobs.is_empty():
		return
	var before: Dictionary = upkeep.stock_view(2)
	check(not farm.commit_auto_job(2,15,jobs[0]) and upkeep.stock_view(2) == before,"physical action rejected outside streaming")
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"remote planting scheduler")
	var after: Dictionary = upkeep.stock_view(2)["counts"]
	check(not farm.plot_view(cell).is_empty() and after["seed"] == before["counts"]["seed"]-1 and after["water"] == before["counts"]["water"]-1,"one seed and water paid for one real crop")
	check(not farm.commit_auto_job(2,15,jobs[0],true),"stale planting cannot spend twice")
	var checkpoint: Dictionary = scene.capture_play_state()
	var raw := Codec.encode(checkpoint,2)
	check(not raw.is_empty() and Codec.decode(raw,2).get("state") == checkpoint,"offscreen crop saved in same farm authority")
	# Controlled test fixture for future day states; the existing farm suite
	# separately verifies natural day growth, weather and maturity.
	farm._plots[cell]["moisture"] = 0
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60) and farm.plot_view(cell)["moisture"] == 2 and upkeep.stock_view(2)["counts"]["water"] == after["water"]-1,"one paid remote watering")
	farm._plots[cell]["growth"] = Crops.definition("seed")["maturity"]
	var supply: Dictionary = upkeep.stock_view(2)["counts"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"remote harvest scheduler")
	var harvest: Dictionary = upkeep.stock_view(2)["counts"]
	check(farm.plot_view(cell).is_empty() and harvest["food_fresh"] == Crops.definition("seed")["food"] and harvest["seed"] == supply["seed"]+Crops.definition("seed")["seeds"],"one mature harvest, real yield, no same-interval replant")
	check(actor.sync_active(Vector2i(1,1)) and farm.auto_jobs(2,15,{},true).is_empty(),"reactivation disables coarse farming")
	var local_jobs: Array = farm.auto_jobs(2,15,{})
	check(local_jobs.size() == 1 and not farm.commit_auto_job(2,15,local_jobs[0],true) and farm.commit_auto_job(2,15,local_jobs[0]),"only local path may plant after reactivation")
	check(upkeep.stock_view(2)["counts"]["seed"] == harvest["seed"]-1 and upkeep.stock_view(2)["counts"]["water"] == harvest["water"]-1,"identical planted recipe after handoff")
	check(scene.restore_play_state(checkpoint),"resume crop from checkpoint")
	freeze(scene)
	check(scene.capture_play_state() == checkpoint,"exact offscreen crop reload")

func total_material(scene: Node,item: String) -> int:
	var upkeep: RefCounted = scene.get("_maintenance")
	var total := 0
	for row in scene.get("_survival").snapshot()["supplies"]["containers"]:
		total += int(row["inventory"]["counts"].get(item,0))
	for base in [1,2]:
		total += int(upkeep.stock_view(base)["counts"].get(item,0))
	for row in upkeep.supply_checkpoint()["cargo"]:
		total += int(row["item"] == item)
	return total

func test_remote_work(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var actors: RefCounted = sim.registry
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var site: RefCounted = scene.get("_shelter")
	var damaged := Vector3i(27,20,0)
	# Remove outbreak hazards in this controlled economy fixture, without
	# granting inventory, altering a claim, or constructing a free crop.
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	check(site.structure_view(damaged).get("hp",0) == 50,"finite damaged scenario barricade")
	check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(-2000,-2000)),"travel outside both work regions")
	scene.get_node("Actors/Player").position = Vector2(actors.actor_view(1)["pixel"])
	check(actors.sync_active(Vector2i(-4,-4)) and actors.outside_active_region(13) and actors.outside_active_region(10),"both communities remote")
	check(not upkeep.commit_worker_repair(2,damaged,13),"local repair cannot execute remote")
	var initial_wood: int = upkeep.stock_view(2)["counts"]["wood"]
	var repair_before := skill_total(sim,[13,14,15],"repair")
	var farm_before := skill_total(sim,[13,14,15],"farming")
	var logistics_before := skill_total(sim,[10,11,12],"logistics")
	var initial_bandages := total_material(scene,"bandage")
	var initial_stone := total_material(scene,"stone")
	var origin: Vector2i = actors.actor_view(10)["pixel"]
	var initial_pack: Dictionary = survival.status_view()["pack"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60),"first coarse repair/logistics interval")
	check(site.structure_view(damaged)["hp"] == 75 and upkeep.stock_view(2)["counts"]["wood"] == initial_wood-1,"one real repair, one wood and one cell reservation")
	check(skill_total(sim,[13,14,15],"repair")==repair_before+1 and skill_total(sim,[13,14,15],"farming")==farm_before+1,"actual repair and planting learn exactly once")
	check(skill_total(sim,[10,11,12],"logistics")==logistics_before,"movement alone learns no delivery skill")
	var next: Vector2i = actors.actor_view(10)["pixel"]
	check(next != origin and (next-origin).length_squared() <= 64 and site.can_step(origin,next-origin,0),"remote route makes one legal step")
	var needs: Vector4i = sim.npc_needs_view(10)["values"]
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),6) and sim.npc_needs_view(10)["values"] == P.advance(needs.x,needs.y,needs.z,needs.w,6,P.Activity.WALK),"remote step uses same walking physiology")
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),54),"next coarse interval")
	check(site.structure_view(damaged)["hp"] == 100 and upkeep.stock_view(2)["counts"]["wood"] == initial_wood-2 and not upkeep.commit_worker_repair(2,damaged,13,true),"full repair has no further debit")
	var carried := {}
	var carrier := 0
	var steps_ok := true
	for interval in range(30):
		if not coarse_ticks(sim,survival,Vector2i(-4,-4),60):
			steps_ok = false
			break
		for id in [10,11,12]:
			if not upkeep.supply_cargo(id).is_empty():
				carrier = id
				carried = upkeep.supply_cargo(id)
				break
		if carrier != 0:
			break
	check(steps_ok and carrier != 0,"coarse worker physically picks up a finite cache")
	if carrier == 0:
		return
	check(not scene.get("_bases").worker_inside(1,carrier) and not upkeep.commit_supply_deposit(1,carrier,true),"no deposit from outside home")
	check(total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone,"cache plus cargo plus stock conserved")
	check(skill_total(sim,[10,11,12],"logistics")==logistics_before,"pickup alone learns no delivery skill")
	check(upkeep.supply_sources(1,carrier,{},true).is_empty() and not upkeep.commit_supply_deposit(1,carrier),"single cargo, physical path denied")
	var saved: Dictionary = scene.capture_play_state()
	var bytes := Codec.encode(saved,3)
	check(not bytes.is_empty() and Codec.decode(bytes,3).get("state") == saved,"remote cargo saved by existing schema")
	var delivery := false
	var stock_before: int = upkeep.stock_view(1)["counts"].get(carried["item"],0)
	var carrier_skill: int = sim.social.person(carrier)["skills"]["logistics"]
	var intervals := 0
	for interval in range(30):
		intervals += 1
		if not coarse_ticks(sim,survival,Vector2i(-4,-4),60):
			break
		if upkeep.supply_cargo(carrier).is_empty():
			delivery = true
			break
	check(delivery and upkeep.stock_view(1)["counts"].get(carried["item"],0) > stock_before,"physical return deposits exactly existing cargo")
	check(sim.social.person(carrier)["skills"]["logistics"]==carrier_skill+1,"paid delivery trains once")
	check(total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone and survival.status_view()["pack"] == initial_pack,"delivery conserves material and player pack")
	var delivered: Dictionary = scene.capture_play_state()
	check(scene.restore_play_state(saved),"restore in-flight remote shipment")
	freeze(scene)
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	actors = sim.registry
	check(scene.capture_play_state() == saved and coarse_ticks(sim,survival,Vector2i(-4,-4),60*intervals) and scene.capture_play_state() == delivered,"deterministic delivery after reload")
	check(scene.restore_play_state(saved),"restore for streaming handoff")
	freeze(scene)
	sim = scene.simulation()
	survival = scene.get("_survival")
	upkeep = scene.get("_maintenance")
	actors = sim.registry
	check(walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(48,48)),"actual player re-enters region")
	scene.get_node("Actors/Player").position = Vector2(actors.actor_view(1)["pixel"])
	check(actors.sync_active(Vector2i.ZERO) and not upkeep.commit_supply_deposit(1,carrier,true) and upkeep.supply_deposit_target(1,carrier,true).is_empty(),"remote cargo path disabled on activation")
	var local_delivered := false
	for interval in range(120):
		if not coarse_ticks(sim,survival,Vector2i.ZERO,6):
			break
		if upkeep.supply_cargo(carrier).is_empty():
			local_delivered = true
			break
	check(local_delivered and total_material(scene,"bandage") == initial_bandages and total_material(scene,"stone") == initial_stone,"one shared cargo delivered locally after handoff")
	check(sim.social.person(carrier)["skills"]["logistics"]==carrier_skill+1,"identical practice reward after active handoff")

func skill_total(sim: RefCounted,ids: Array,skill: String) -> int:
	var total := 0
	for id in ids:
		total+=int(sim.social.person(id)["skills"][skill])
	return total

func test_social(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var social: RefCounted = sim.social
	var board: RefCounted = scene.get("_agriculture").planting_orders()
	var start: Dictionary = scene.capture_play_state()
	check(start["schema"]==Codec.SCHEMA and start["social"]["people"].size()==14 and social.person(1).is_empty(),"one social record per NPC, no duplicate player")
	check(social.person(10)["family"]==social.person(11)["family"] and social.person(10)["family"]!=social.person(13)["family"] and social.trust(10,11)==60 and social.trust(10,13)==0,"household history without global relationship")
	check(social.person(10)["caution"]!=social.person(11)["caution"] and social.person(10)["age"]>=18 and social.person(10)["name"]!="","deterministic distinct identities")
	check(social.leader(1)==10 and social.leader(2)==13,"founders initially lead")
	for kind in ["duplicate_person","foreign_person","fear_limit","xp_limit","future_tick","duplicate_link","foreign_link","self_link","foreign_leader","bad_type","degree_limit","reverse_limit","player_trust_limit","player_trust_type","age_future","age_origin","invalid_household","invalid_discontent","future_membership","changed_founder_household"]:
		var bad := start.duplicate(true)
		match kind:
			"duplicate_person": bad["social"]["people"][1]=bad["social"]["people"][0].duplicate(true)
			"foreign_person": bad["social"]["people"][0]["id"]=1
			"fear_limit": bad["social"]["people"][0]["fear"]=101
			"xp_limit": bad["social"]["people"][0]["xp"][0]=1001
			"future_tick": bad["social"]["tick"]+=1
			"duplicate_link": bad["social"]["links"].append(bad["social"]["links"][0].duplicate())
			"foreign_link": bad["social"]["links"][0]["a"]=1
			"self_link": bad["social"]["links"][0]["a"]=bad["social"]["links"][0]["b"]
			"foreign_leader": bad["social"]["leaders"][0]["leader"]=13
			"bad_type": bad["schema"]=float(Codec.SCHEMA)
			"reverse_limit": bad["social"]["links"][0]["reverse"]=101
			"player_trust_limit": bad["social"]["people"][0]["player_trust"]=-1
			"player_trust_type": bad["social"]["people"][0]["player_trust"]=0.0
			"age_future": bad["social"]["people"][0]["age_last_day"]=99999999
			"age_origin": bad["social"]["people"][0]["age_origin_day"]=-1
			"invalid_household": bad["social"]["people"][0]["household"]=Social.household_id(2,3)
			"invalid_discontent": bad["social"]["people"][0]["discontent"]=Social.DISCONTENT_LIMIT+1
			"future_membership": bad["social"]["people"][0]["membership_tick"]=bad["social"]["tick"]+1
			"changed_founder_household": bad["social"]["people"][8]["household"]=0
			"degree_limit":
				bad["social"]["links"]=[]
				for id in range(3,12):
					bad["social"]["links"].append({"a":2,"b":id,"trust":1,"reverse":1})
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state()==start,"reject social "+kind+" atomically")
	var legacy := {"schema":29,"world":start["world"],"independent":start["independent"]}
	var raw := schema29_fixture(legacy,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state")==legacy,"legacy 29 decoded without rewrite")
	var new_raw:=Codec.encode(start,1)
	check(LegacyLiving.decode(new_raw,1).get("status")=="incompatible","legacy reader cannot silently downgrade social state")
	var oversized:=new_raw.slice(0,new_raw.size()-Codec.DIGEST_SIZE)
	oversized.encode_s32(20,int(Social.MAX_LINKS)+1)
	oversized.append_array(Digest.digest(oversized))
	check(Codec.decode(oversized,1).get("status")=="corrupt","bounded binary link count despite valid digest")
	var path := "user://living-social-migration-test"
	var old_store := Store.new(path,LegacyLiving)
	DirAccess.make_dir_recursive_absolute(path)
	var legacy_file := FileAccess.open(path+"/outbreak-00000001.ozsave",FileAccess.WRITE)
	legacy_file.store_buffer(raw)
	legacy_file.close()
	check(old_store.load_latest().get("status")=="ok" and LegacyLiving.encode(legacy,1).is_empty(),"legacy generation readable but never written by new codec")
	var before := FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(path+"/outbreak-00000001.ozsave"))
	var new_store := Store.new(path,Codec)
	check(scene.restore_play_state(new_store.load_latest()["state"]),"migrate legacy in memory")
	freeze(scene)
	var migrated: Dictionary = scene.capture_play_state()
	check(migrated==start and new_store.save(migrated).get("generation")==2,"schema38 saves a new generation")
	check(FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(path+"/outbreak-00000001.ozsave"))==before and old_store.load_latest().get("status")=="incompatible","old bytes preserved and rollback blocked safely")
	sim=scene.simulation()
	social=sim.social
	var actors: RefCounted = sim.registry
	var survival: RefCounted = scene.get("_survival")
	board=scene.get("_agriculture").planting_orders()
	# Keep this social fixture deterministic: remove all eight outbreak NPCs;
	# actors remain in the registry and their identity history is retained.
	for id in range(2,10):
		actors.mark_dead(id)
	check(actors.apply_npc_injury_damage(11,30),"injured resident fixture")
	check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(-2000,-2000)),"social simulation offscreen")
	scene.get_node("Actors/Player").position=Vector2(actors.actor_view(1)["pixel"])
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60) and social.person(11)["stress"]>0,"stress reacts to own injury remotely")
	var same: Dictionary = social.checkpoint()
	check(social.sample(sim.get("_npc_observer")) and social.checkpoint()==same,"same-tick social sample cannot repeat")
	check(actors.set_threat(11,true) and coarse_ticks(sim,survival,Vector2i(-4,-4),60) and social.person(11)["fear"]==5,"fear responds to actual flee state")
	check(actors.set_threat(11,false) and coarse_ticks(sim,survival,Vector2i(-4,-4),60) and social.person(11)["fear"]==0 and social.person(11)["stress"]>0,"fear recovers independently of injury stress")
	var trust_before: int = social.trust(13,14)+social.trust(13,15)+social.trust(14,15)
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),600),"physical contact sampling")
	var trust_after: int = social.trust(13,14)+social.trust(13,15)+social.trust(14,15)
	check(trust_after>trust_before and social.trust(10,13)==0,"contact builds trust only among near community peers")
	check(actors.mark_dead(10) and social.person(10)["family"]==1 and social.leader(1)==0,"death keeps identity and vacates leadership immediately")
	# The real scene advances the board every frame after sim.tick_survival.
	board.advance(false)
	check(coarse_ticks(sim,survival,Vector2i(-4,-4),60) and social.leader(1) in [11,12] and social.leader(2)==13 and not board.members_at(1).has(10),"deterministic succession after founder death")
	var leader: int = social.leader(1)
	var saved: Dictionary = scene.capture_play_state()
	var encoded := Codec.encode(saved,4)
	check(not encoded.is_empty() and Codec.decode(encoded,4).get("state")==saved,"succession and relationships persist")
	check(scene.restore_play_state(saved),"restore successor")
	freeze(scene)
	check(scene.simulation().social.leader(1)==leader and scene.capture_play_state()==saved,"exact continuation of successor and emotions")

# Format fixtures independently build retired wrappers from the old layouts.
func schema29_fixture(state: Dictionary,generation: int) -> PackedByteArray:
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var body := PackedByteArray()
	body.resize(20+8*state["independent"].size())
	for i in range(5):
		body.encode_s32(4*i,[Previous.MAGIC,29,generation,payload.size(),state["independent"].size()][i])
	var offset := 20
	for row in state["independent"]:
		body.encode_s32(offset,row["base"])
		body.encode_s32(offset+4,row["founder"])
		offset+=8
	body.append_array(payload)
	body.append_array(Digest.digest(body))
	return body

func legacy_social_fixture(state: Dictionary,generation: int,schema: int) -> PackedByteArray:
	var raw := Codec.encode(state,generation)
	var nested := LegacyLiving.encode({"schema":LegacyLiving.SCHEMA,"world":state["world"],"independent":state["independent"]},generation) if schema in [33,34,35,36,37] else schema29_fixture(state,generation)
	var body := raw.slice(0,Codec.HEADER)
	body.encode_s32(4,schema)
	body.encode_s32(12,nested.size())
	var offset := Codec.HEADER
	for row in state["social"]["people"]:
		body.append_array(raw.slice(offset,offset+(28 if schema==30 else (Codec.SURVEY_PERSON_BYTES if schema==37 else (Codec.DISCOVERY_PERSON_BYTES if schema==36 else (Codec.MIGRATION_PERSON_BYTES if schema==35 else (Codec.MEMBERSHIP_PERSON_BYTES if schema==34 else Codec.DIRECTIONAL_PERSON_BYTES)))))))
		offset+=Codec.PERSON_BYTES
	for row in state["social"]["links"]:
		body.append_array(raw.slice(offset,offset+(12 if schema==30 else Codec.LINK_BYTES)))
		offset+=Codec.LINK_BYTES
	body.append_array(raw.slice(offset,offset+Codec.LEADER_BYTES*state["social"]["leaders"].size()))
	body.append_array(nested)
	body.append_array(Digest.digest(body))
	return body

func schema30_fixture(state: Dictionary,generation: int) -> PackedByteArray:
	return legacy_social_fixture(state,generation,30)

func row_xp(social: RefCounted,id: int,skill: int) -> int:
	for row in social.checkpoint()["people"]:
		if row["id"]==id:
			return row["xp"][skill]
	return -1

func test_social_b(scene: Node) -> void:
	var sim: RefCounted = scene.simulation()
	var social: RefCounted = sim.social
	var actors: RefCounted = sim.registry
	var initial: Dictionary = scene.capture_play_state()
	var directional := initial.duplicate(true)
	directional["social"]["people"][0]["player_trust"]=37
	directional["social"]["links"][0]["reverse"]=23
	var raw31 := legacy_social_fixture(directional,1,31)
	var expected31 := directional.duplicate(true)
	expected31["schema"]=31
	for row in expected31["social"]["people"]:
		for field in ["household","discontent","membership_tick","known_base","migration_target","migration_tick","community_lead","survey_phase","survey_sector","survey_tick","lead_pixel","lead_tick","visit_base","visit_pixel"]:
			row.erase(field)
	check(Codec.decode(raw31,1).get("state")==expected31 and Codec.encode(expected31,1).is_empty(),"legacy31 direction and player trust retained, read-only")
	check(scene.restore_play_state(expected31),"legacy31 restored")
	freeze(scene)
	check(scene.capture_play_state()==directional,"legacy31 exact current state")
	var raw33:=legacy_social_fixture(directional,1,33)
	var expected33:=expected31.duplicate(true)
	expected33["schema"]=33
	check(Codec.decode(raw33,1).get("state")==expected33 and Codec.encode(expected33,1).is_empty(),"legacy33 directional state read-only")
	check(scene.restore_play_state(expected33),"legacy33 migrates current state")
	freeze(scene)
	check(scene.capture_play_state()==directional,"legacy33 exact current state")
	var raw34:=legacy_social_fixture(directional,1,34)
	var expected34:=directional.duplicate(true)
	expected34["schema"]=34
	for row in expected34["social"]["people"]:
		for field in ["known_base","migration_target","migration_tick","community_lead","survey_phase","survey_sector","survey_tick","lead_pixel","lead_tick","visit_base","visit_pixel"]:
			row.erase(field)
	check(Codec.decode(raw34,1).get("state")==expected34 and Codec.encode(expected34,1).is_empty(),"schema34 membership reads without new migration fields")
	check(scene.restore_play_state(expected34),"schema34 migrates into new session")
	freeze(scene)
	check(scene.capture_play_state()==directional,"schema34 preserves prior social state exactly")

	check(scene.restore_play_state(initial),"restore initial social fixture")
	freeze(scene)
	var old_bytes := schema30_fixture(initial,1)
	var old: Dictionary = Codec.decode(old_bytes,1)
	check(old.get("status")=="ok" and old["state"]["schema"]==30 and not old["state"]["social"]["people"][0].has("player_trust"),"read legacy30 layout without reinterpretation")
	var legacy_store := "user://living-schema30-migration"
	DirAccess.make_dir_recursive_absolute(legacy_store)
	var old_path := legacy_store+"/outbreak-00000001.ozsave"
	var file := FileAccess.open(old_path,FileAccess.WRITE)
	file.store_buffer(old_bytes)
	file.close()
	var store := Store.new(legacy_store,Codec)
	check(scene.restore_play_state(store.load_latest().get("state",{})),"legacy30 migrates in memory")
	freeze(scene)
	check(scene.capture_play_state()==initial and store.save(initial).get("generation")==2 and FileAccess.get_file_as_bytes(old_path)==old_bytes,"legacy30 original bytes retained; new 38 generation")
	sim=scene.simulation()
	social=sim.social
	actors=sim.registry
	# Exercise the paid-work notification hook in isolation. Actual medical
	# transactions are covered separately by Shelter's regression inventory.
	social.record_aid(14,13)
	check(social.trust(13,14)==65 and social.trust(14,13)==61,"aid distinguishes recipient trust from helper trust")
	var changed: Dictionary=scene.capture_play_state()
	check(Codec.decode(Codec.encode(changed,3),3).get("state")==changed,"directional trust exact binary roundtrip")
	# Controlled education fixture: only two adjacent residents, no danger.
	for id in range(2,13):
		actors.mark_dead(id)
	actors.mark_dead(15)
	sim.regions.refresh()
	scene.get("_agriculture").planting_orders().advance(false)
	var observer: RefCounted=sim.get("_npc_observer")
	var snapshot: Dictionary=social.checkpoint()
	for row in snapshot["people"]:
		if row["id"]==13:
			row["xp"]=[100,100,300,800]
		elif row["id"]==14:
			row["xp"]=[100,100,100,100]
	check(social.restore(snapshot) and social.prefers_logistics(13) and not social.prefers_logistics(14),"trained worker prefers logistics; untrained falls back to cultivation")
	var now: int=sim.clock.tick_of_day()
	check(sim.clock.advance_ticks(Social.CONTACT_INTERVAL-now%Social.CONTACT_INTERVAL) and observer.observe(sim.clock,actors),"advance one fixture contact phase")
	var seed_before: Dictionary=scene.get("_maintenance").stock_view(2)
	var xp_before:=row_xp(social,14,Social.Skill.MEDICINE)
	var teacher_before:=row_xp(social,13,Social.Skill.MEDICINE)
	check(social.sample(observer,0,sim._social_safe) and row_xp(social,14,Social.Skill.MEDICINE)==xp_before+Social.LESSON_XP and row_xp(social,13,Social.Skill.MEDICINE)==teacher_before,"trusted nearby peer learns bounded XP, no teacher skill loss")
	check(scene.get("_maintenance").stock_view(2)==seed_before,"lesson produces no resources")
	var after: Dictionary=social.checkpoint()
	check(social.sample(observer,0,sim._social_safe) and social.checkpoint()==after,"lesson cannot repeat in same clock phase")
	# Move the real player away. Identical physical peer contact can teach
	# offscreen, while unsafe or distressed peers cannot.
	check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(-2000,-2000)) and actors.sync_active(Vector2i(-4,-4)) and actors.outside_active_region(13),"education remote fixture")
	check(sim.clock.advance_ticks(Social.CONTACT_INTERVAL) and observer.observe(sim.clock,actors) and social.sample(observer,0,sim._social_safe) and row_xp(social,14,Social.Skill.MEDICINE)==xp_before+2*Social.LESSON_XP,"same lesson reward offscreen")
	var remote_xp:=row_xp(social,14,Social.Skill.MEDICINE)
	check(sim.clock.advance_ticks(Social.CONTACT_INTERVAL) and observer.observe(sim.clock,actors) and social.sample(observer,0,func(_id):return false) and row_xp(social,14,Social.Skill.MEDICINE)==remote_xp,"unsafe contact grants no lesson")
	check(actors.set_threat(14,true) and sim.clock.advance_ticks(Social.CONTACT_INTERVAL) and observer.observe(sim.clock,actors) and social.sample(observer,0,sim._social_safe) and row_xp(social,14,Social.Skill.MEDICINE)==remote_xp,"fleeing NPC cannot learn")
	# Restore original world for a real scheduler conversation. No repeated
	# key press can advance the global sample or grant recruitment authority.
	check(scene.restore_play_state(initial),"restore fresh conversation world")
	freeze(scene)
	sim=scene.simulation()
	social=sim.social
	actors=sim.registry
	var survival: RefCounted=scene.get("_survival")
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(176,48)),"walk to actual resident")
	scene.get_node("Actors/Player").position=Vector2(actors.actor_view(1)["pixel"])
	actors.sync_active(Vector2i.ZERO)
	var party: RefCounted=scene.get("_escort")
	party.contact=10
	check(party.in_reach(actors,10) and not party.command(KEY_1,actors,scene.get("_bases"),scene.get("_agriculture")),"trust does not confer recruitment")
	check(coarse_ticks(sim,survival,Vector2i.ZERO,600) and social.person(10)["player_trust"]==1 and social.person(11)["player_trust"]==0,"conversation grants trust only to addressed NPC on real scheduler")
	var conversation_saved: Dictionary=scene.capture_play_state()
	check(Codec.decode(Codec.encode(conversation_saved,4),4).get("state")==conversation_saved,"player trust and social state persist")
	party.contact=0
	check(coarse_ticks(sim,survival,Vector2i.ZERO,600) and social.person(10)["player_trust"]==1,"closed conversation cannot keep gaining trust")

func test_aging(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var social: RefCounted=sim.social
	var origin: int=social.person(10)["age"]
	var dead_origin: int=social.person(11)["age"]
	var observer: RefCounted=sim.get("_npc_observer")
	# Clock-only calendar fixture; no year of economy or mortality simulated.
	check(sim.registry.mark_dead(11) and sim.clock.advance_ticks(Calendar.YEAR_DAYS*Clock.TICKS_PER_DAY) and social.sample(observer),"one fictional calendar year elapses")
	check(social.person(10)["age"]==origin+1 and social.person(11)["age"]==dead_origin,"living age advances, historical age frozen")
	var saved: Dictionary=social.checkpoint()
	# Domain restoration only: the unrelated agriculture/clock evolution
	# was intentionally not simulated in this unit fixture.
	var model:=Social.new()
	check(model.configure(sim.clock,sim.registry,scene.get("_bases"),scene.get("_agriculture").planting_orders()) and model.restore(saved) and model.person(10)["age"]==origin+1 and model.person(11)["age"]==dead_origin,"age origin and last observation survive social restore")
	check(sim.clock.advance_ticks(Calendar.YEAR_DAYS*Clock.TICKS_PER_DAY) and social.sample(observer) and social.person(10)["age"]==origin+2 and social.person(11)["age"]==dead_origin,"age remains calendar-based over a second year")
	# A newcomer inherits no elapsed years from older residents.
	var newcomer: int=sim.registry.spawn_at(Vector2i(-2000,-2000))
	check(newcomer>0 and social.person(newcomer)["age"]==Social.identity(newcomer)["age"],"new ID starts at its own initial age")
	check(sim.clock.advance_ticks(60) and social.sample(observer) and social.person(newcomer)["age"]==Social.identity(newcomer)["age"],"newcomer registered without retroactive age")

func test_specialization(scene: Node,remote: bool) -> void:
	var sim: RefCounted=scene.simulation()
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var farm: RefCounted=scene.get("_agriculture")
	var actor_id:=15
	var cell:=Vector3i(29,19,0)
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	# Test-only topology: move one existing finite cache, never mint stock.
	# This gives both valid opportunities in the same chunk without changing
	# the actual scenario or any saved trusted container topology.
	upkeep._supplies._containers[1]["pixel"]=Vector2i(976,624)
	if remote:
		check(walk_to(actors,Vector2i(48,48)) and walk_to(actors,Vector2i(-2000,48)) and walk_to(actors,Vector2i(-2000,-2000)) and actors.sync_active(Vector2i(-4,-4)),"specialization remote fixture")
		scene.get_node("Actors/Player").position=Vector2(actors.actor_view(1)["pixel"])
	check(sim.clock.advance_ticks(6) and sim.get("_npc_observer").observe(sim.clock,actors),"specialization physiology sampled")
	var stock: Dictionary=upkeep.stock_view(2)["counts"]
	var before: Vector2i=actors.actor_view(actor_id)["pixel"]
	var state: Dictionary=sim.social.checkpoint()
	for row in state["people"]:
		if row["id"]==actor_id:
			row["xp"]=[100,100,800,100]
	check(sim.social.restore(state) and not upkeep.supply_sources(2,actor_id,{},remote).is_empty() and not farm.auto_jobs(2,actor_id,{},remote).is_empty(),"both skill-neutral opportunities available")
	var available: bool=sim._remote_optional_work(2,actor_id,{},{}) if remote else sim._npc_seek_optional_work(actor_id)
	check(available and actors.actor_view(actor_id)["pixel"]==before+Vector2i(8,0) and farm.plot_view(cell).is_empty() and upkeep.stock_view(2)["counts"]==stock,"logistics skill changes actual work choice; walking pays nothing")
	check(actors.move_step(actor_id,Vector2i(-8,0)) and actors.actor_view(actor_id)["pixel"]==before,"return to same choice location")
	for row in state["people"]:
		if row["id"]==actor_id:
			row["xp"]=[800,100,100,100]
	check(sim.social.restore(state),"change provisional skill fixture")
	available=sim._remote_optional_work(2,actor_id,{},{}) if remote else sim._npc_seek_optional_work(actor_id)
	if not remote:
		sim._npc_commit_farm_jobs()
	check(available and not farm.plot_view(cell).is_empty() and upkeep.stock_view(2)["counts"]["seed"]==stock["seed"]-1 and upkeep.stock_view(2)["counts"]["water"]==stock["water"]-1,"cultivation skill changes real work choice with unchanged paid recipe")

func test_report_reconciliation(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var witness: Vector2i=actors.actor_view(10)["pixel"]
	var enemy: int=actors.spawn_at(witness+Vector2i(8,0))
	if enemy==0:
		enemy=actors.spawn_at(witness+Vector2i(0,8))
	check(enemy>0 and actors.expose(enemy) and actors.advance_ticks(480),"real threat in independent claim")
	upkeep.scout_observe_danger(1,10,enemy)
	check(actors.mark_dead(enemy),"remove fixture threat")
	check(upkeep.scout_exchange(1,10,11)>0,"R7d direct local exchange inside independent community")
	var reports: Array=upkeep.scout_report_checkpoint()
	check(not reports.is_empty() and upkeep.scout_report_summary(11)["danger"]>0,"listener stores distinct secondhand knowledge")
	if reports.is_empty():
		return
	check(upkeep.scout_exchange(1,11,10)==0 and upkeep.scout_report_checkpoint()==reports,"reported danger cannot circulate as direct observation")
	var state: Dictionary=scene.capture_play_state()
	check(state.get("schema")==Codec.SCHEMA and state["world"].get("schema")==Reports.SCHEMA and state["world"]["reports"]==reports,"schema38 nests R7d reports")
	var raw:=Codec.encode(state,5)
	check(not raw.is_empty() and Codec.decode(raw,5).get("state")==state,"claims, social data and reports round-trip together")
	var shelter_raw:=Reports.encode(state["world"],5)
	check(not shelter_raw.is_empty() and Reports.decode(shelter_raw,5).get("state")==state["world"],"Shelter 29 retains its own binary format")
	check(Codec.decode(shelter_raw,5).get("status")!="ok" and Reports.decode(raw,5).get("status")!="ok","neither profile misreads another wrapper")
	check(scene.restore_play_state(Codec.decode(raw,5).get("state",{})),"restore nested R7d state")
	freeze(scene)
	check(scene.capture_play_state()==state and scene.get("_maintenance").scout_report_checkpoint()==reports,"exact restored reports with source and timestamps")
	var invalid:=state.duplicate(true)
	invalid["world"]["reports"][0]["sender"]=invalid["world"]["reports"][0]["worker"]
	check(Codec.encode(invalid,6).is_empty() and not scene.restore_play_state(invalid) and scene.capture_play_state()==state,"invalid nested report rejected atomically")
	var legacy:=state.duplicate(true)
	legacy["schema"]=31
	check(Codec.restore(legacy).is_empty(),"legacy31 must not reinterpret nested R7d schema29")

# Keep the actual player/clock, power, observer, wound and registry
# settlement aligned while isolating social decisions from unrelated AI
# movement and stock transactions. A separate test below enters via tick_survival.
func membership_phase(scene: Node) -> bool:
	var sim: RefCounted=scene.simulation()
	var survival: RefCounted=scene.get("_survival")
	var power: RefCounted=scene.get("_power")
	var count: int=Social.CONTACT_INTERVAL-sim.clock.tick_of_day()%Social.CONTACT_INTERVAL
	for i in range(count):
		if not survival.step_world(Session.Activity.REST,1,true,false,false):
			return false
		if not power.synchronized_with_clock() and not power.process_slot():
			return false
	var observer: RefCounted=sim.get("_npc_observer")
	return sim.registry.advance_ticks(count) and sim.get("_npc_wounds").advance() and observer.observe(sim.clock,sim.registry) and sim.social.sample(observer,0,sim._social_safe,scene.get("_maintenance"),sim._social_membership_free)

func test_membership(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var social: RefCounted=sim.social
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	var visitor: int=actors.spawn_at(Vector2i(184,48))
	check(visitor>0 and actors.sync_active(Vector2i.ZERO) and scene.get("_bases").worker_inside(1,visitor),"visitor physically inside independent base")
	check(social._set_link(visitor,10,59,0) and membership_phase(scene) and board.member_base(visitor)==0,"unilateral trust cannot recruit")
	check(social.trust(visitor,10)==61 and social.trust(10,visitor)==2,"real contact builds directional trust equally without granting membership")
	check(social._set_link(visitor,10,80,80),"bilateral trust fixture")
	var party: RefCounted=scene.get("_escort")
	party.contact=visitor
	check(membership_phase(scene) and board.member_base(visitor)==0 and social.trust(visitor,10)==80,"player conversation blocks admission")
	party.contact=0
	check(actors.set_threat(visitor,true) and membership_phase(scene) and board.member_base(visitor)==0,"fleeing visitor cannot consent")
	check(actors.set_threat(visitor,false),"visitor returns to routine")
	check(actors.sync_active(Vector2i(-4,-4)) and not sim._social_membership_free(visitor) and membership_phase(scene) and board.member_base(visitor)==0,"offscreen contact cannot change membership")
	check(actors.sync_active(Vector2i.ZERO),"physical contact restored")
	var stock: RefCounted=upkeep._stocks[1]
	check(stock.apply({"water":-10}) and membership_phase(scene) and board.member_base(visitor)==0,"leader declines new member while ration reserve is insufficient")
	check(stock.apply({"water":10}),"controlled reserve restored")
	var before: Dictionary=upkeep.stock_view(1)
	var position: Vector2i=actors.actor_view(visitor)["pixel"]
	var pack: Dictionary=scene.get("_survival").status_view()["pack"]
	check(membership_phase(scene) and board.member_base(visitor)==1 and board.members_at(1)==[10,11,12,visitor],"free NPC joins automatically through sole membership board")
	check(upkeep.stock_view(1)["counts"]==before["counts"] and scene.get("_survival").status_view()["pack"]["counts"]==pack["counts"] and actors.actor_view(visitor)["pixel"]==position,"admission no material creation, player debit or teleport")
	check(not board.enroll_independent(2,visitor) and not scene.get("_bases").can_access_stock(1),"unique affiliation and private stock preserved")
	var joined: Dictionary=scene.capture_play_state()
	check(not Codec.encode(joined,1).is_empty() and Codec.decode(Codec.encode(joined,1),1).get("state")==joined,"membership plus cooldown roundtrip")
	# Test-only cargo/mission gate fixtures; no transaction is claimed here.
	upkeep._supply_cargo[12]={"worker":12,"base":1,"source":1,"item":"water"}
	check(not sim._social_membership_free(12),"carrier cannot abandon paid cargo")
	upkeep._supply_cargo.erase(12)
	upkeep._expeditions[1]={"base":1,"worker":12,"phase":upkeep.EXP_OUT,"target":Vector2i(320,48),"tick":sim.clock.tick_of_day()}
	check(not sim._social_membership_free(12),"active expedition prevents exit")
	upkeep._expeditions.erase(1)
	check(stock.apply({"water":-10}),"scarcity fixture")
	# Restore affinity before departure assertions so member 12 has no
	# reciprocal support while the admitted visitor retains their host tie.
	for peer in [10,11,visitor]:
		social._set_link(12,peer,0,0)
	for i in range(Social.UNSUPPORTED_LEAVE-1):
		check(membership_phase(scene) and board.member_base(12)==1,"scarcity evaluated without abrupt departure")
	var leave_stock: Dictionary=upkeep.stock_view(1)
	var leave_pos: Vector2i=actors.actor_view(12)["pixel"]
	check(membership_phase(scene) and board.member_base(12)==0 and board.member_base(10)==1 and board.member_base(11)==1,"unpaired resident voluntarily exits, founder and existing household preserved")
	check(upkeep.stock_view(1)["counts"]==leave_stock["counts"] and actors.actor_view(12)["pixel"]==leave_pos,"departure does not duplicate stock or teleport")
	check(stock.apply({"water":10}) and social._set_link(12,10,100,100),"reserve and affinity restored")
	var departed: Dictionary=scene.capture_play_state()
	var store:=Store.new("user://living-membership-test",Codec)
	check(store.save(departed).get("status")=="ok" and scene.restore_play_state(store.load_latest().get("state",{})),"F5/F9-equivalent departed membership restored")
	freeze(scene)
	sim=scene.simulation()
	social=sim.social
	board=scene.get("_agriculture").planting_orders()
	check(scene.capture_play_state()==departed and board.member_base(12)==0,"departure and cooldown persistent")
	for _i in range(2):
		check(membership_phase(scene) and board.member_base(12)==0,"cooldown prevents immediate oscillation")
	check(membership_phase(scene) and board.member_base(12)==1,"voluntary readmission after cooldown")
	# Formation of a chosen household is bilateral, not an automatic family
	# assignment at recruitment. Contact candidates rotate over peers.
	check(social._set_link(12,visitor,79,1) and membership_phase(scene) and social.person(12)["family"]==0 and social.person(visitor)["family"]==0,"unilateral affinity does not form household")
	check(social._set_link(12,visitor,80,80),"mutual household preference")
	for _i in range(5):
		if social.person(12)["family"]!=0:
			break
		check(membership_phase(scene),"actual bounded peer contact phase")
	var household: int=social.person(12)["family"]
	check(household==Social.household_id(12,visitor) and social.person(visitor)["family"]==household and social.person(10)["family"]==1,"new chosen household, initial family unchanged")
	var formed: Dictionary=scene.capture_play_state()
	check(Codec.decode(Codec.encode(formed,2),2).get("state")==formed and scene.restore_play_state(formed),"family and membership saved together")
	freeze(scene)
	check(scene.capture_play_state()==formed and scene.simulation().social.person(visitor)["family"]==household,"family preserved across load")
	var invalid:=formed.duplicate(true)
	for row in invalid["social"]["people"]:
		if row["id"]==visitor:
			row["household"]=0
	check(Codec.encode(invalid,3).is_empty() and not scene.restore_play_state(invalid) and scene.capture_play_state()==formed,"orphaned household rejected atomically")
	var no_link:=formed.duplicate(true)
	for i in range(no_link["social"]["links"].size()-1,-1,-1):
		var link: Dictionary=no_link["social"]["links"][i]
		if link["a"]==12 and link["b"]==visitor:
			no_link["social"]["links"].remove_at(i)
	check(Codec.encode(no_link,3).is_empty() and not scene.restore_play_state(no_link) and scene.capture_play_state()==formed,"fabricated family without bilateral link rejected")

func test_membership_scheduler(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var survival: RefCounted=scene.get("_survival")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	# Pause other autonomous work only in this fixture to make the
	# resident's routine remain in the settlement before the contact phase.
	upkeep._set_autonomy(1,false)
	var count: int=Social.CONTACT_INTERVAL-sim.clock.tick_of_day()%Social.CONTACT_INTERVAL-1
	check(coarse_ticks(sim,survival,Vector2i.ZERO,count),"runtime reaches next contact boundary")
	var host: Vector2i=actors.actor_view(10)["pixel"]
	var outsider: int=actors.spawn_at(host)
	check(outsider>0 and scene.get("_bases").worker_inside(1,outsider) and sim.social._set_link(outsider,10,58,58),"contact-ready outsider fixture")
	check(coarse_ticks(sim,survival,Vector2i.ZERO,1) and board.member_base(outsider)==1,"actual tick_survival automatically admits consenting visitor")
	check(upkeep._stocks[1].apply({"water":-10}) and coarse_ticks(sim,survival,Vector2i.ZERO,Social.CONTACT_INTERVAL-1),"runtime scarcity before departure boundary")
	var state: Dictionary=sim.social.checkpoint()
	for row in state["people"]:
		if row["id"]==12:
			row["discontent"]=Social.UNSUPPORTED_LEAVE-1
	check(sim.social.restore(state) and scene.get("_bases").worker_inside(1,12),"resident reaches last patience threshold")
	check(coarse_ticks(sim,survival,Vector2i.ZERO,1) and board.member_base(12)==0,"actual tick_survival automatically releases discontented NPC")

# Walk the real route with one bounded legal step per call. Fixture-only
# outward reconnaissance establishes firsthand knowledge before scarcity.
func migration_walk(sim: RefCounted,upkeep: RefCounted,id: int,returning: bool) -> bool:
	for step in range(500):
		var begin:=Time.get_ticks_usec()
		var route: Dictionary=upkeep.migration_route(1,2,id,returning)
		migration_samples.append(Time.get_ticks_usec()-begin)
		if route.get("status")=="access":
			return true
		if route.get("status")!="walking" or not sim.registry.move_step(id,route["delta"]):
			print("MIGRATION_ROUTE_STOP ",id," ",step," ",sim.registry.actor_view(id)["pixel"]," ",route)
			return false
	return false

func test_discovery(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var social: RefCounted=sim.social
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	check(social.person(12)["discovered_base"]==0 and membership_phase(scene) and social.person(12)["discovered_base"]==0,"no remote discovery")
	check(migration_walk(sim,upkeep,12,false),"discovery fixture walks physically")
	check(membership_phase(scene) and social.person(12)["discovered_base"]==2 and not social.person(12)["discovery_reported"] and social.person(12)["known_base"]==0,"firsthand encounter is not an invitation")
	check(board.member_base(12)==1 and social.migration_target(12)==0,"discovery grants no membership or migration")
	check(social.person(10)["discovered_base"]==0,"no remote broadcast home")
	check(migration_walk(sim,upkeep,12,true),"discoverer physically returns")
	check(social._set_link(10,12,80,80),"trusted peer fixture")
	for i in range(3):
		check(membership_phase(scene),"real rotating social contact phase")
	check(social.person(10)["discovered_base"]==2 and social.person(10)["discovery_reported"] and social.person(10)["known_base"]==0,"direct report through trusted peer contact without invitation")
	check(social.person(11)["discovered_base"]==0,"no untrusted report")
	check(social._set_link(10,11,90,90),"trusted second-hop fixture")
	social._share_community_lead(10,11)
	check(social.person(11)["discovered_base"]==0,"reported lead cannot be retransmitted as firsthand")
	var state: Dictionary=scene.capture_play_state()
	var raw:=Codec.encode(state,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state")==state,"schema38 preserves provenance")
	var legacy:=legacy_social_fixture(state,1,35)
	var decoded:=Codec.decode(legacy,1)
	check(decoded.get("status")=="ok","schema35 byte fixture is readable")
	var staged:=Codec.restore(decoded.get("state",{}))
	check(not staged.is_empty() and staged["simulation"].social.person(12)["discovered_base"]==0,"legacy migration initializes unknown leads")
	var bad:=state.duplicate(true)
	bad["social"]["people"][0]["community_lead"]=999
	check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad),"reject nonexistent community lead")
	check(scene.restore_play_state(state),"reload social discovery")
	freeze(scene)
	check(scene.simulation().social.person(10)["discovery_reported"],"report provenance survives reload")
	scene.get("_escort").contact=10
	check(scene._talk_text().contains("Comunidade conhecida: 2 (relato)"),"conversation displays report provenance")

func test_survey(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var social: RefCounted=sim.social
	var actors: RefCounted=sim.registry
	var survival: RefCounted=scene.get("_survival")
	var bases: RefCounted=scene.get("_bases")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	check(social.person(12)["discovered_base"]==0 and social.survey_phase(12)==Social.SURVEY_IDLE,"survey initial ignorance")
	var initial: Dictionary=scene.capture_play_state()
	var old36:=Codec.decode(legacy_social_fixture(initial,1,36),1)
	var staged36:=Codec.restore(old36.get("state",{}))
	check(not staged36.is_empty() and staged36["simulation"].social.survey_phase(12)==Social.SURVEY_IDLE,"schema36 migration defaults to no expedition")
	var started:=false
	var left:=false
	var found:=false
	var returned:=false
	var legal:=true
	var peak:=0
	var reloaded:=false
	var demo_saved:=false
	for i in range(6000):
		var before: Vector2i=actors.actor_view(12)["pixel"]
		if not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false):
			check(false,"live scheduler survey tick")
			break
		var after: Vector2i=actors.actor_view(12)["pixel"]
		var phase: int=social.survey_phase(12)
		if phase!=Social.SURVEY_IDLE:
			started=true
			peak=maxi(peak,absi(after.x-176)+absi(after.y-80))
			if not bases.worker_inside(1,12):
				left=true
			if (after-before).length()>8 or bases.base_at(Vector3i(floori(float(after.x)/32),floori(float(after.y)/32),0)) not in [0,1]:
				legal=false
		if started and not demo_saved and "--oz-survey-demo-save" in OS.get_cmdline_user_args():
			var demo:=Store.new("user://living-world-survey-demo/v1",Codec)
			check(demo.save(scene.capture_play_state()).get("status")=="ok","isolated survey demo saved")
			demo_saved=true
		if left and not reloaded and phase==Social.SURVEY_OUT and peak>300:
			var in_flight: Dictionary=scene.capture_play_state()
			var raw:=Codec.encode(in_flight,1)
			check(not raw.is_empty() and Codec.decode(raw,1).get("state")==in_flight,"survey checkpoint roundtrip midflight")
			for invalid in ["survey_phase","survey_sector","survey_tick"]:
				var bad:=in_flight.duplicate(true)
				for row in bad["social"]["people"]:
					if row["id"]==12:
						row[invalid]=999999999999
				check(Codec.encode(bad,1).is_empty(),"reject invalid "+invalid)
			check(not sim._social_membership_free(12),"survey blocks concurrent membership change")
			scene.get("_escort").contact=12
			sim._npc_social_survey_step(12)
			check(actors.actor_view(12)["pixel"]==after,"conversation pauses survey")
			scene.get("_escort").contact=0
			check(scene._maintenance.social_survey_route(1,12,99,false).is_empty(),"reject invalid frontier sector")
			check(scene.restore_play_state(in_flight),"reload in-flight survey")
			freeze(scene)
			sim=scene.simulation()
			social=sim.social
			actors=sim.registry
			survival=scene.get("_survival")
			bases=scene.get("_bases")
			board=scene.get("_agriculture").planting_orders()
			check(social.survey_phase(12)==Social.SURVEY_OUT and actors.actor_view(12)["pixel"]==after,"exact survey position and phase restored")
			reloaded=true
		if social.person(12)["discovered_base"]==2:
			found=true
		if started and phase==Social.SURVEY_IDLE and bases.worker_inside(1,12):
			returned=true
			break
		if i%600==0:
			print("OZ_SURVEY_TRACE ",i," ",phase," ",after," lead ",social.person(12)["discovered_base"]," sector ",social.survey_sector(12)," host ",actors.actor_view(13)["pixel"]," host state ",actors.actor_view(13)["state"])
	check(started and left,"live scheduler dispatches actual scout")
	check(legal and board.member_base(12)==1,"bounded walking no foreign territory or affiliation change")
	check(found,"physical discovery by autonomous survey")
	check(returned and reloaded,"scout physically returns to original claim after F5/F9-equivalent restore")
	check(social.person(12)["known_base"]==0 and social.migration_target(12)==0,"discovery not an invitation")
	print("OZ_SURVEY_RESULT ",started," ",left," ",found," ",returned," PEAK ",peak)
	
# Continuation of the live autonomous survey. A new local resident
# learns the exact public encounter from the scout through trusted contact.
func test_reported_visit(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var social: RefCounted=sim.social
	var actors: RefCounted=sim.registry
	var survival: RefCounted=scene.get("_survival")
	var bases: RefCounted=scene.get("_bases")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	var upkeep: RefCounted=scene.get("_maintenance")
	var source: Dictionary=social._people[12]
	var reported: Vector2i=source["lead_pixel"]
	check(source["community_lead"]==2 and source["lead_tick"]>0 and bases.base_at(Vector3i(floori(float(reported.x)/32),floori(float(reported.y)/32),0))==0,"scout remembers its actual public encounter")
	if source["lead_tick"]==0:
		return
	var resident: int=actors.spawn_at(actors.actor_view(12)["pixel"])
	check(resident>0 and actors.sync_active(Vector2i.ZERO) and board.enroll_independent(1,resident),"local unpaired resident fixture")
	social._sync_people()
	check(social.person(resident)["discovered_base"]==0 and not social.person(resident)["lead_located"],"new resident has no distant coordinates")
	check(social._set_link(12,resident,65,65),"trusted but unpaired peers")
	for i in range(4):
		if social.person(resident)["discovery_reported"]:
			break
		check(membership_phase(scene),"physical trusted report phase")
	check(social.person(resident)["discovery_reported"] and social._people[resident]["lead_pixel"]==reported and social._people[resident]["lead_tick"]==source["lead_tick"],"report copies encounter point and original observation time")
	check(social.person(resident)["known_base"]==0 and board.member_base(resident)==1,"report is not consent or membership")
	if not social.person(resident)["discovery_reported"]:
		return
	var report_state: Dictionary=scene.capture_play_state()
	var old37:=Codec.decode(legacy_social_fixture(report_state,1,37),1)
	var restored37:=Codec.restore(old37.get("state",{}))
	check(not restored37.is_empty() and restored37["simulation"].social.person(resident)["discovery_reported"] and not restored37["simulation"].social.person(resident)["lead_located"],"legacy37 preserves ID-only report without inventing a location")
	var started:=false
	var direct:=false
	var returned:=false
	var legal:=true
	var reloaded:=false
	for i in range(7000):
		var before: Vector2i=actors.actor_view(resident)["pixel"]
		if not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false):
			check(false,"live visit tick")
			break
		var phase: int=social.survey_phase(resident)
		var after: Vector2i=actors.actor_view(resident)["pixel"]
		if social.visit_base(resident)!=0:
			started=true
			if social.visit_pixel(resident)!=reported or (after-before).length()>8 or bases.base_at(Vector3i(floori(float(after.x)/32),floori(float(after.y)/32),0)) not in [0,1]:
				legal=false
			if not reloaded and phase==Social.SURVEY_OUT and (after-before).length()>0 and not bases.worker_inside(1,resident):
				var active: Dictionary=scene.capture_play_state()
				var raw:=Codec.encode(active,1)
				check(not raw.is_empty() and Codec.decode(raw,1).get("state")==active,"directed visit persisted with frozen reported target")
				for field in ["lead_tick","visit_base","visit_pixel"]:
					var bad:=active.duplicate(true)
					for row in bad["social"]["people"]:
						if row["id"]==resident:
							row[field]=Vector2i(99999,99999) if field=="visit_pixel" else 999999999999
					check(Codec.encode(bad,1).is_empty(),"reject malformed "+field)
				check(upkeep.social_survey_route(1,resident,0,false,true,Vector2i(880,624)).is_empty(),"foreign claim point cannot authorize entry")
				if "--oz-visit-demo-save" in OS.get_cmdline_user_args():
					var demo:=Store.new("user://living-world-visit-demo/v1",Codec)
					check(demo.save(active).get("status")=="ok","isolated directed visit demo")
				check(scene.restore_play_state(active),"reload active visit")
				freeze(scene)
				sim=scene.simulation()
				social=sim.social
				actors=sim.registry
				survival=scene.get("_survival")
				bases=scene.get("_bases")
				board=scene.get("_agriculture").planting_orders()
				upkeep=scene.get("_maintenance")
				check(social.visit_base(resident)==2 and social.visit_pixel(resident)==reported and actors.actor_view(resident)["pixel"]==after,"exact saved destination and position")
				reloaded=true
		if social.person(resident)["discovered_base"]==2 and not social.person(resident)["discovery_reported"]:
			direct=true
		if started and phase==Social.SURVEY_IDLE and bases.worker_inside(1,resident):
			returned=true
			break
		if i%600==0:
			print("OZ_VISIT_TRACE ",i," id ",resident," phase ",phase," dest ",social.visit_base(resident)," pixel ",after)
	check(started and reloaded,"live scheduler selects reported visit and resumes")
	check(legal and board.member_base(resident)==1,"public walking only and original affiliation")
	check(direct,"recipient confirms report through own physical contact")
	check(returned,"recipient returns physically")
	check(social.person(resident)["known_base"]==0 and social.migration_target(resident)==0,"confirmation still does not create invitation")
	print("OZ_VISIT_RESULT ",resident," ",started," ",direct," ",returned," target ",reported)

func test_migration(scene: Node) -> void:
	var sim: RefCounted=scene.simulation()
	var actors: RefCounted=sim.registry
	var upkeep: RefCounted=scene.get("_maintenance")
	var board: RefCounted=scene.get("_agriculture").planting_orders()
	var social: RefCounted=sim.social
	var bases: RefCounted=scene.get("_bases")
	for id in range(2,10):
		actors.mark_dead(id)
	sim.regions.refresh()
	var peer: int=actors.spawn_at(Vector2i(184,48))
	check(peer>0 and actors.sync_active(Vector2i.ZERO) and board.enroll_independent(1,peer),"migration household fixture enrolled")
	social._sync_people()
	check(social._set_link(12,peer,80,80),"bilateral household tie")
	social._form_household(12,peer)
	check(social.person(12)["family"]==Social.household_id(12,peer),"chosen household formed")
	check(social.person(12)["known_base"]==0 and social.person(peer)["known_base"]==0,"unknown claim excluded before direct contact")
	for id in [12,peer]:
		if not migration_walk(sim,upkeep,id,false):
			check(false,"actual route to destination is traversable")
			return
		check(bases.worker_inside(2,id) and board.member_base(id)==1,"physical reconnaissance without enrollment")
		check(social._set_link(id,13,80,80),"reciprocal affinity fixture")
		check(membership_phase(scene) and social.person(id)["known_base"]==2,"knowledge learned from physical leader contact")
		if not migration_walk(sim,upkeep,id,true):
			check(false,"actual route home is traversable")
			return
		check(bases.worker_inside(1,id),"physical return from visit")
	check(upkeep._stocks[1].apply({"water":-10}),"scarcity triggers household decision")
	for _i in range(Social.DISCONTENT_LIMIT+1):
		check(membership_phase(scene),"scarcity phase evaluated")
	check(social.migration_target(12)==2 and social.migration_target(peer)==2 and board.member_base(12)==1 and board.member_base(peer)==1,"household starts coordinated plan, affiliation unchanged")
	if social.migration_target(12)!=2:
		return
	var old_position: Vector2i=actors.actor_view(12)["pixel"]
	sim._npc_migration_step(12)
	var moved: Vector2i=actors.actor_view(12)["pixel"]
	check(moved!=old_position and (moved-old_position).length()<=8,"scheduler walks bounded physical step")
	var active: Dictionary=scene.capture_play_state()
	var old35:=Codec.decode(legacy_social_fixture(active,1,35),1)
	var migrated35:=Codec.restore(old35.get("state",{}))
	check(not migrated35.is_empty() and migrated35["simulation"].social.migration_target(12)==2 and migrated35["simulation"].social.person(12)["discovered_base"]==2,"legacy35 retains migration and derives firsthand lead from invitation")
	# Optional physical acceptance fixture; a separate save directory
	# prevents this synthetic scenario from touching the normal profile.
	if "--oz-migration-only" in OS.get_cmdline_user_args() and "--oz-migration-demo-save" in OS.get_cmdline_user_args():
		var demo:=Store.new("user://living-world-migration-demo/v1",Codec)
		var saved: Dictionary=demo.save(active)
		if saved.get("status")!="ok" or saved.get("generation")!=1:
			check(false,"isolated physical fixture creation")
		else:
			print("OZ_MIGRATION_DEMO_READY")
	var raw:=Codec.encode(active,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state")==active and scene.restore_play_state(active),"in-flight plan and position roundtrip")
	freeze(scene)
	sim=scene.simulation()
	actors=sim.registry
	upkeep=scene.get("_maintenance")
	board=scene.get("_agriculture").planting_orders()
	social=sim.social
	bases=scene.get("_bases")
	scene.get("_escort").contact=12
	check(scene._talk_text().contains("Migração • Destino: comunidade 2"),"outbound status shown in conversation")
	scene.get("_escort").contact=0
	var broken:=active.duplicate(true)
	for row in broken["social"]["people"]:
		if row["id"]==peer:
			row["migration_target"]=0
			row["migration_tick"]=0
	check(Codec.encode(broken,1).is_empty() and not scene.restore_play_state(broken),"split household plan rejected")
	check(not board.transfer_independent(1,2,[12,peer]),"board rejects transfer before both arrive")
	var hold: Vector2i=actors.actor_view(12)["pixel"]
	check(actors.set_threat(12,true),"threat interruption fixture")
	sim._npc_migration_step(12)
	check(actors.actor_view(12)["pixel"]==hold and social.migration_target(12)==2,"danger pauses migration without rewriting plan")
	actors.set_threat(12,false)
	# Test the real scheduler before restoring the deterministic decision fixture.
	var survival: RefCounted=scene.get("_survival")
	check(coarse_ticks(sim,survival,Vector2i.ZERO,sim.AI_INTERVAL) and actors.actor_view(12)["pixel"]!=hold,"live tick_survival runs migration movement")
	# Exercise the same running scheduler continuously, without calling
	# the route/membership helpers that isolate the other test scenarios.
	var integrated:=true
	var ticks:=0
	for i in range(Social.MIGRATION_TIMEOUT):
		if not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false) or board.member_base(12)!=board.member_base(peer):
			integrated=false
			break
		ticks=i+1
		if board.member_base(12)==2:
			break
	check(integrated and board.member_base(12)==2 and board.member_base(peer)==2,"continuous live scheduler completes joint migration without manual steps")
	print("OZ_MIGRATION_LIVE_TICKS ",ticks," AFFILIATION ",board.member_base(12)," ",board.member_base(peer))
	check(scene.restore_play_state(active),"restore the active decision fixture")
	freeze(scene)
	sim=scene.simulation()
	actors=sim.registry
	upkeep=scene.get("_maintenance")
	board=scene.get("_agriculture").planting_orders()
	social=sim.social
	bases=scene.get("_bases")
	# Stock at the destination may change after invitations were learned.
	check(upkeep._stocks[2].apply({"water":-10}),"destination reserve withdrawn after departure")
	check(membership_phase(scene) and social.migration_target(12)==2,"remote stock change not magically known to travellers")
	check(migration_walk(sim,upkeep,12,false) and migration_walk(sim,upkeep,peer,false),"both arrive at changed destination")
	check(membership_phase(scene) and social.migration_target(12)==-2 and social.migration_target(peer)==-2 and board.member_base(12)==1 and board.member_base(peer)==1,"host refuses without splitting family or granting affiliation")
	scene.get("_escort").contact=12
	check(scene._talk_text().contains("Migração • Retorno à comunidade 1"),"return status shown in conversation")
	scene.get("_escort").contact=0
	var returning: Dictionary=scene.capture_play_state()
	check(Codec.decode(Codec.encode(returning,2),2).get("state")==returning,"returning plan checkpoint")
	check(migration_walk(sim,upkeep,12,true) and migration_walk(sim,upkeep,peer,true),"refused family physically returns")
	check(membership_phase(scene) and social.migration_target(12)==0 and social.migration_target(peer)==0,"real return terminates plan with cooldown")
	# Rewind this isolated test scene only, not a user save.
	check(scene.restore_play_state(active),"restore active plan for success branch")
	freeze(scene)
	sim=scene.simulation()
	actors=sim.registry
	upkeep=scene.get("_maintenance")
	board=scene.get("_agriculture").planting_orders()
	social=sim.social
	bases=scene.get("_bases")

	var before1: Dictionary=upkeep.stock_view(1)["counts"]
	var before2: Dictionary=upkeep.stock_view(2)["counts"]
	check(migration_walk(sim,upkeep,12,false) and membership_phase(scene) and board.member_base(12)==1,"first arrival cannot split family")
	check(migration_walk(sim,upkeep,peer,false),"second household member walks to destination")
	check(membership_phase(scene) and board.member_base(12)==2 and board.member_base(peer)==2,"host accepts entire household atomically")
	check(upkeep.stock_view(1)["counts"]==before1 and upkeep.stock_view(2)["counts"]==before2,"relocation creates no stock or transfer credit")
	check(social.person(12)["family"]==Social.household_id(12,peer) and social.migration_target(12)==0 and social.migration_target(peer)==0 and social.person(12)["known_base"]==0 and social.person(peer)["known_base"]==0,"family identity preserved and consumed invitations cleared")
	check(not Codec.encode(scene.capture_play_state(),2).is_empty(),"arrived household save valid")
	if not migration_samples.is_empty():
		migration_samples.sort()
		print("OZ_MIGRATION_ROUTE_SAMPLES ",migration_samples.size()," P95_US ",migration_samples[mini(migration_samples.size()-1,ceili(migration_samples.size()*0.95)-1)]," MAX_US ",migration_samples[-1])


func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	freeze(scene)
	if not scene.get("_living_world"):
		push_error("Run with --oz-outbreak --oz-shelter --oz-living-world")
		quit(1)
		return
	if "--oz-visit-only" in OS.get_cmdline_user_args():
		test_survey(scene)
		test_reported_visit(scene)
		print("OZ_VISIT_CHECKS ",checks," FAIL ",fails)
		quit(0 if fails==0 else 1)
		return
	if "--oz-survey-only" in OS.get_cmdline_user_args():
		test_survey(scene)
		print("OZ_SURVEY_CHECKS ",checks," FAIL ",fails)
		quit(0 if fails==0 else 1)
		return
	if "--oz-discovery-only" in OS.get_cmdline_user_args():
		test_discovery(scene)
		print("OZ_DISCOVERY_CHECKS ",checks," FAIL ",fails)
		quit(0 if fails==0 else 1)
		return
	if "--oz-migration-only" in OS.get_cmdline_user_args():
		test_migration(scene)
		print("OZ_LIVING_WORLD_CHECKS ",checks," FAIL ",fails)
		if fails==0:
			print("OZ_LIVING_WORLD_PASS")
		quit(0 if fails==0 else 1)
		return
	var sim: RefCounted = scene.simulation()
	var bases: RefCounted = scene.get("_bases")
	var farm: RefCounted = scene.get("_agriculture")
	var upkeep: RefCounted = scene.get("_maintenance")
	var survival: RefCounted = scene.get("_survival")
	var board: RefCounted = farm.planting_orders()
	check(bases.independent_ids() == [1,2] and bases.active_id() == 0,"two independent claims, no player claim")
	check(sim.registry.count() == 15 and board.members_at(1) == [10,11,12] and board.members_at(2) == [13,14,15],"six unique persistent residents")
	var initial: Dictionary = upkeep.stock_view(1)
	check(initial["counts"] == {"water":12,"food":12,"wood":4,"seed":3},"bounded initial endowment")
	check(not upkeep.initialize_independent(1) and upkeep.stock_view(1) == initial,"no duplicate endowment")
	check(not board.enroll_independent(2,10),"no duplicate member")
	check(not bases.occupy(1) and not bases.abandon(1) and not bases.expand_community(1),"no player claim authority")
	var start: Dictionary = scene.capture_play_state()
	check(start.get("schema") == Codec.SCHEMA,"separate schema")
	var raw := Codec.encode(start,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state") == start,"exact binary roundtrip")
	check(Previous.decode(raw,1).get("status") == "incompatible" and Codec.decode(Previous.encode(start["world"],1),1).get("status") == "incompatible","bidirectional save isolation")
	if raw.size() > 20:
		var corrupt := raw.duplicate()
		corrupt[16] ^= 1
		check(Codec.decode(corrupt,1).get("status") == "corrupt","wrong digest")
	for kind in ["duplicate","missing_actor","player_owner","wrong_member","wrong_base","omitted_claim","changed_founder"]:
		var bad := start.duplicate(true)
		match kind:
			"duplicate": bad["independent"].append(bad["independent"][0].duplicate())
			"missing_actor": bad["independent"][0]["founder"] = 999
			"player_owner": bad["independent"][0]["founder"] = 1
			"wrong_member": bad["independent"][0]["founder"] = 2
			"wrong_base": bad["independent"][0]["base"] = 999
			"omitted_claim": bad["independent"].pop_back()
			"changed_founder": bad["independent"][0]["founder"] = 11
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state() == start,"atomic invalid "+kind)
	var store := Store.new(Codec.DIRECTORY,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == start,"F5 independent profile")
	scene._handle_save_action("load")
	freeze(scene)
	check(scene.capture_play_state() == start,"F9 preserves exact identity and stock")
	sim = scene.simulation()
	bases = scene.get("_bases")
	upkeep = scene.get("_maintenance")
	survival = scene.get("_survival")
	farm = scene.get("_agriculture")
	board = farm.planting_orders()
	check(not upkeep.initialize_independent(1),"no endowment after reload")
	# Simulate a streaming handoff without moving the real player or rewriting
	# any worker identity. Only the coarse ration path is eligible offscreen.
	check(sim.registry.sync_active(Vector2i(3,3)) and sim.registry.outside_active_region(10),"remote handoff")
	check(not sim.registry.outside_active_region(13),"nearby community stays physical")
	# Use the real scheduler and shared clock/physiology throughout.
	var tick_ok := true
	for i in range(6):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok,"sample generated")
	var npc: Dictionary = sim.npc_needs_checkpoint()
	for row in npc["records"]:
		if row["id"] in [10,11,12]:
			row["thirst"] = P.LIMIT
			row["intent"] = Priority.Intent.WATER
	check(sim.restore_npc_needs(npc),"critical thirst fixture")
	var before_pack: Dictionary = survival.status_view()["pack"]
	var before_actor: Dictionary = sim.registry.actor_view(10)
	check(upkeep.remote_ration(1,10,"water") == "water" and upkeep.remote_ration(2,13,"water").is_empty(),"remote versus active ration gate")
	check(not upkeep.consume_worker_ration(1,10,"water"),"physical debit denied remotely")
	tick_ok = true
	for i in range(54):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok,"remote settlement through real scheduler")
	var east_cost := 0 if farm.plot_view(Vector3i(29,19,0)).is_empty() else 1
	check(upkeep.stock_view(1)["counts"]["water"] == 9 and upkeep.stock_view(2)["counts"]["water"] == 12-east_cost,"three paid rations in only remote community; east pays only its own farm")
	check(sim.npc_needs_view(10)["values"].y < P.LIMIT and sim.registry.actor_view(10) == before_actor,"physiology relieved, no teleport or duplicate actor")
	check(survival.status_view()["pack"] == before_pack,"player pack untouched")
	tick_ok = true
	for i in range(60):
		tick_ok = sim.tick_survival(Vector2i(3,3),survival,Session.Activity.REST,true,false,false) and tick_ok
	check(tick_ok and upkeep.stock_view(1)["counts"]["water"] == 9,"no repeated critical debit")
	check(sim.registry.sync_active(Vector2i(0,0)) and upkeep.remote_ration(1,10,"water").is_empty(),"reactivation ends coarse work")
	# Authorization must also hold when player is standing on the claim.
	check(walk_to(sim.registry,Vector2i(48,48)) and walk_to(sim.registry,Vector2i(176,48)),"physical sample on claim")
	check(not bases.can_access_stock(1) and not upkeep.transfer(1,"water",1,false),"no theft via stock transfer")
	check(not bases.occupy(1) and not bases.abandon(1),"no takeover inside claim")
	var party: RefCounted = scene.get("_escort")
	party.contact = 10
	check(party.in_reach(sim.registry,10) and not party.command(KEY_1,sim.registry,bases,scene.get("_agriculture")) and party.members.is_empty(),"resident refuses recruitment")
	check(not survival.build_shelter(scene.get("_shelter"),Vector3i(5,2,0),"wall"),"no player building in foreign claim")
	check(not bases.player_may_modify(Vector3i(5,2,0)) and not bases.player_may_modify(Vector3i(5,2,1)),"property edit denied")
	check(bases.create_base(Rect2i(4,1,3,3)) == 0,"overlap denied")
	scene.queue_free()
	await process_frame
	var farming_scene = Preview.instantiate()
	root.add_child(farming_scene)
	freeze(farming_scene)
	test_farming(farming_scene)
	farming_scene.queue_free()
	await process_frame
	var work_scene = Preview.instantiate()
	root.add_child(work_scene)
	freeze(work_scene)
	test_remote_work(work_scene)
	work_scene.queue_free()
	await process_frame
	var social_scene=Preview.instantiate()
	root.add_child(social_scene)
	freeze(social_scene)
	test_social(social_scene)
	social_scene.queue_free()
	await process_frame
	var social_b_scene=Preview.instantiate()
	root.add_child(social_b_scene)
	freeze(social_b_scene)
	test_social_b(social_b_scene)
	social_b_scene.queue_free()
	await process_frame
	var aging_scene=Preview.instantiate()
	root.add_child(aging_scene)
	freeze(aging_scene)
	test_aging(aging_scene)
	aging_scene.queue_free()
	await process_frame
	for remote in [false,true]:
		var specialty_scene=Preview.instantiate()
		root.add_child(specialty_scene)
		freeze(specialty_scene)
		test_specialization(specialty_scene,remote)
		specialty_scene.queue_free()
		await process_frame
	var report_scene=Preview.instantiate()
	root.add_child(report_scene)
	freeze(report_scene)
	test_report_reconciliation(report_scene)
	report_scene.queue_free()
	await process_frame
	for model in [true,false]:
		var member_scene=Preview.instantiate()
		root.add_child(member_scene)
		freeze(member_scene)
		if model:
			test_membership(member_scene)
		else:
			test_membership_scheduler(member_scene)
		member_scene.queue_free()
		await process_frame
	var discovery_scene=Preview.instantiate()
	root.add_child(discovery_scene)
	freeze(discovery_scene)
	test_discovery(discovery_scene)
	discovery_scene.queue_free()
	await process_frame
	var survey_scene=Preview.instantiate()
	root.add_child(survey_scene)
	freeze(survey_scene)
	test_survey(survey_scene)
	test_reported_visit(survey_scene)
	survey_scene.queue_free()
	await process_frame
	var migration_scene=Preview.instantiate()
	root.add_child(migration_scene)
	freeze(migration_scene)
	test_migration(migration_scene)
	migration_scene.queue_free()
	await process_frame
	print("OZ_LIVING_WORLD_CHECKS ",checks," FAIL ",fails)
	if fails == 0:
		print("OZ_LIVING_WORLD_PASS")
	quit(0 if fails == 0 else 1)
