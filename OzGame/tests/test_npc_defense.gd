extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/npc_injury_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Defense = preload("res://shelter/npc_defense_policy.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Civil = preload("res://shelter/companion.gd")
const P = preload("res://survival/physiology.gd")
const Layout = preload("res://world/building_layout.gd")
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

func party_add(scene: Node,id: int,mode: int = Civil.Mode.WAIT) -> void:
	var civil := Civil.new()
	civil.set_order(id,mode)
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

func _run() -> void:
	var record := {"state":Registry.State.ROUTINE,"health":100,"cooldown":0}
	var fresh := {"values":Vector4i(0,0,P.LIMIT,P.LIMIT)}
	check(Defense.ready(record,fresh),"healthy protector")
	for hp in [0,30,50]:
		record["health"] = hp
		check(not Defense.ready(record,fresh),"wounded protector must flee %d"%hp)
	record["health"] = 100
	record["cooldown"] = 1
	check(not Defense.ready(record,fresh),"cooldown")
	record["cooldown"] = 0
	for v in [Vector4i(P.LIMIT,0,P.LIMIT,P.LIMIT),Vector4i(0,P.LIMIT,P.LIMIT,P.LIMIT),Vector4i(0,0,Defense.MIN_ENERGY,P.LIMIT),Vector4i(0,0,P.LIMIT,0)]:
		check(not Defense.ready(record,{"values":v}),"critical needs gate")
	check(not Defense.ready(record,{}),"unsampled needs gate")
	var actors := Registry.new()
	check(actors.configure([1,1,1,1],10000,7) and actors.configure_combat(12,20,10,1),"policy fixture")
	var guard := actors.spawn_at(Vector2i(48,32))
	var healthy := actors.spawn_at(Vector2i(42,32))
	var wounded := actors.spawn_at(Vector2i(54,32))
	var z1 := actors.spawn_at(Vector2i(44,32))
	var z2 := actors.spawn_at(Vector2i(58,32))
	check(actors.expose(z1) and actors.expose(z2) and actors.advance_ticks(4) and actors.sync_active(Vector2i.ZERO),"two real enemies")
	for i in range(5):
		check(actors.attack(z2,wounded) and actors.advance_ticks(1),"actual inflicted wound")
	var all := actors.active_ids()
	var allies: Array[int] = [healthy,wounded]
	check(Defense.select(actors,guard,allies,all) == {"enemy":z1,"ally":wounded},"lowest ally HP first, then nearer enemy")
	# Remove the nearer enemy, so the remaining option protects the wounded.
	check(actors.mark_dead(z1) and Defense.select(actors,guard,allies,actors.active_ids()) == {"enemy":z2,"ally":wounded},"dead target ignored")
	var none: Array[int] = []
	check(Defense.select(actors,guard,none,actors.active_ids()).is_empty(),"no allies, no defense")
	var distant: int = actors.spawn_at(Vector2i(74,32))
	var distant_allies: Array[int] = [distant]
	check(Defense.select(actors,guard,distant_allies,actors.active_ids()).is_empty(),"no defense when ally is beyond enemy reach")
	var far_guard: int = actors.spawn_at(Vector2i(74,32))
	check(Defense.select(actors,far_guard,allies,actors.active_ids()).is_empty(),"no pursuit to an enemy outside guard reach")
	check(actors.sync_active(Vector2i(3,3)) and Defense.select(actors,guard,allies,actors.active_ids()).is_empty(),"inactive guard")
	# Wall and floor geometry is not bypassed, even with wider test reach.
	var walls := Registry.new()
	check(walls.configure([1,1,1,1],10000,7) and walls.configure_combat(80,20,10,1),"geometry fixture")
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var outside := walls.spawn_at(origin+Vector2i(30,-10))
	var inside := walls.spawn_at(origin+Vector2i(30,18))
	var upper := walls.spawn_at(origin+Vector2i(40,18),1)
	var threat := walls.spawn_at(origin+Vector2i(35,18))
	check(outside>0 and inside>0 and upper>0 and threat>0 and walls.expose(threat) and walls.advance_ticks(4) and walls.sync_active(Vector2i.ZERO),"wall geometry actors")
	var indoor: Array[int] = [inside]
	var upstairs: Array[int] = [upper]
	check(Defense.select(walls,outside,indoor,walls.active_ids()).is_empty(),"wall prevents protector sensing enemy")
	check(Defense.select(walls,inside,upstairs,walls.active_ids()).is_empty(),"other floor ally ineligible")
	# Live Shelter scheduler: guard has WAIT order and a nearby wounded group ally.
	var scene := fixture()
	var sim: RefCounted = scene.simulation()
	actors = sim.registry
	guard = actors.spawn_at(Vector2i(80,32))
	wounded = actors.spawn_at(Vector2i(86,32))
	var outsider := actors.spawn_at(Vector2i(82,36))
	party_add(scene,guard)
	party_add(scene,wounded)
	ticks(scene,6)
	check(not sim.npc_needs_view(guard).is_empty(),"guard observed")
	check(sim._npc_defense_allies(guard) == [1,wounded],"party protects player and companions")
	scene.get("_escort").contact = guard
	check(sim._npc_defense_allies(guard).is_empty(),"conversation does not create defense role")
	scene.get("_escort").contact = 0
	var z := actors.spawn_at(Vector2i(90,32))
	check(actors.expose(z) and actors.advance_ticks(480),"live threat")
	for i in range(5):
		check(actors.attack(z,wounded) and actors.advance_ticks(60),"wound through real combat")
	sim.regions.refresh()
	var saved: Dictionary = scene.capture_play_state()
	check(saved.get("schema") == Codec.SCHEMA and not Codec.encode(saved,1).is_empty(),"confirmed wounds now activate schema 22")
	var pos: Vector2i = actors.actor_view(guard)["pixel"]
	ticks(scene,6)
	check(sim.npc_defenses().get(guard,{}) == {"enemy":z,"ally":wounded},"scheduler protects wounded companion")
	check(actors.actor_view(z)["health"] == 80 and actors.actor_view(guard)["cooldown"] == 60,"registry deals damage and consumes cooldown")
	check(actors.actor_view(guard)["pixel"] == pos and actors.actor_view(guard)["state"] == Registry.State.FLEE,"defense replaces movement; preserves threat state")
	check(not sim.npc_defenses().has(wounded) and not sim.npc_defenses().has(outsider),"wounded and unrelated outsider do not attack")
	var group: RefCounted = scene.get("_escort")
	check(group.members[guard].mode == Civil.Mode.WAIT and group.summary(actors,sim.npc_defenses()).contains("defendendo"),"order preserved, accurate HUD")
	var after: Dictionary = scene.capture_play_state()
	check(not after.is_empty(),"checkpoint after actual attack")
	# Reload the exact pre-attack state, replay six ticks, compare ALL domains.
	check(scene.restore_play_state(saved),"restore before action")
	scene.get_node("Actors/Player").set_physics_process(false)
	ticks(scene,6)
	check(scene.capture_play_state() == after,"deterministic defense continuation")
	sim = scene.simulation()
	actors = sim.registry
	check(sim.npc_defenses().has(guard),"transient event recomputed")
	ticks(scene,6)
	check(actors.actor_view(z)["health"] == 80 and not sim.npc_defenses().has(guard),"no duplicate attack during cooldown")
	check(actors.mark_dead(z),"end danger")
	ticks(scene,6)
	check(actors.actor_view(guard)["state"] == Registry.State.ROUTINE and scene.get("_escort").members[guard].mode == Civil.Mode.WAIT,"previous order resumes")
	# Real F5/F9 flow uses same schema; ephemeral event not a replay queue.
	var dir := ProjectSettings.globalize_path("user://oz-npc-defense-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store := Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	check(scene.restore_play_state(after),"restore post-hit")
	scene.get_node("Actors/Player").set_physics_process(false)
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == after,"real F5")
	scene._handle_save_action("load")
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.capture_play_state() == after and scene.simulation().npc_defenses().is_empty(),"real F9, no stale event")
	ticks(scene,6)
	check(scene.simulation().registry.actor_view(z)["health"] == 80,"no post-load repeated hit")
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	# Same-base residents can protect each other without being escorts.
	scene = fixture()
	sim = scene.simulation()
	actors = sim.registry
	var bases: RefCounted = scene.get("_bases")
	var board: RefCounted = scene.get("_agriculture").planting_orders()
	guard = actors.spawn_at(Vector2i(80,32))
	wounded = actors.spawn_at(Vector2i(86,32))
	check(bases.create_base(Rect2i(0,0,16,12)) == 1 and board.enroll(1,guard) and board.enroll(1,wounded),"same community")
	ticks(scene,6)
	# Find close positions after routine and create a visible enemy next to both.
	var at: Vector2i = actors.actor_view(guard)["pixel"]
	z = actors.spawn_at(at+Vector2i(4,0))
	check(z > 0 and actors.expose(z) and actors.advance_ticks(480),"community danger")
	check(sim._npc_defense_allies(guard) == [wounded],"only same claim ally")
	var other_board: RefCounted = scene.get("_agriculture").planting_orders()
	check(other_board.assign(1,1,guard,Vector3i(10,4,0),"seed").get("worker") == guard,"delegated task assigned")
	check(sim._npc_defense_allies(guard).is_empty(),"busy worker keeps task priority")
	check(board.cancel(1) and sim._npc_defense_allies(guard) == [wounded],"cancelled task restores defense eligibility")
	ticks(scene,6)
	check(actors.actor_view(z)["health"] < 100 and not sim.npc_defenses().is_empty(),"community reacts without escort")
	check(board.leave(wounded) and sim._npc_defense_allies(guard).is_empty(),"lost affiliation immediately excludes ally")
	scene.queue_free()
	await process_frame
	print("C02C NPC DEFENSE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
