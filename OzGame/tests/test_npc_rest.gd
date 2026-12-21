extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/npc_rest_codec.gd")
const Previous = preload("res://shelter/npc_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const P = preload("res://survival/physiology.gd")
const Observer = preload("res://survival/npc_observer.gd")
const Needs = preload("res://survival/npc_needs.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Policy = preload("res://shelter/npc_rest_policy.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Clock = preload("res://core/world_clock.gd")
const Civil = preload("res://shelter/companion.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func run_ticks(scene: Node,count: int) -> void:
	for i in range(count):
		scene._physics_process(0.0)

func row(state: Dictionary,id: int) -> Dictionary:
	var old: Dictionary = state["world"] if state.get("schema") == Codec.SCHEMA else state
	for entry in old["npc"]["records"]:
		if entry["id"] == id:
			return entry
	return {}

func _run() -> void:
	check(Policy.covered(Vector2i(208,224),0) and not Policy.covered(Vector2i(208,280),0) and not Policy.covered(Vector2i(208,224),1),"ground roof not open door or upper")
	check(Policy.wants_rest(Vector4i(0,0,Policy.REST_START,P.LIMIT),false),"start threshold")
	check(not Policy.wants_rest(Vector4i(0,0,Policy.REST_START+1,P.LIMIT),false) and Policy.wants_rest(Vector4i(0,0,Policy.REST_END-1,P.LIMIT),true),"hysteresis")
	check(not Policy.wants_rest(Vector4i(Needs.RATION_TRIGGER,0,0,0),true) and not Policy.wants_rest(Vector4i(0,Needs.RATION_TRIGGER,0,0),true),"critical food and water beat rest")
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"Shelter started")
	var sim: RefCounted = scene.simulation()
	var bases: RefCounted = scene.get("_bases")
	var farm: RefCounted = scene.get("_agriculture")
	check(sim.registry.mark_dead(2) and sim.registry.mark_dead(3),"isolate infected from sleep fixture")
	check(bases.create_base(Rect2i(0,0,16,12)) == 1 and farm.planting_orders().enroll(1,6),"enrolled resident and local house")
	var legacy: Dictionary = scene.capture_play_state()
	check(legacy.get("schema") == Previous.SCHEMA,"unused sleep keeps schema 20")
	var tired: Dictionary = row(legacy,6)
	tired["energy"] = P.LIMIT/5
	tired["stamina"] = P.LIMIT/10
	tired["intent"] = Priority.Intent.REST
	check(scene.restore_play_state(legacy),"legacy exhausted resident")
	body.set_physics_process(false)
	sim = scene.simulation()
	var initial: Vector2i = sim.registry.actor_view(6)["pixel"]
	var safe_steps := true
	var energy_before: int = sim.npc_needs_view(6)["values"].z
	var started := false
	for i in range(90):
		var old: Vector2i = sim.registry.actor_view(6)["pixel"]
		energy_before = sim.npc_needs_view(6)["values"].z
		run_ticks(scene,6)
		var at: Vector2i = sim.registry.actor_view(6)["pixel"]
		if at != old and ((at-old).length() > 8 or not scene.get("_shelter").can_step(old,at-old,0)):
			safe_steps = false
		if sim.npc_is_resting(6):
			started = true
			break
	check(started and sim.registry.actor_view(6)["pixel"] != initial and safe_steps,"walks physically into covered house")
	check(Policy.covered(sim.registry.actor_view(6)["pixel"],0),"actually under roof")
	check(sim.npc_needs_view(6)["values"].z <= energy_before,"first sample grants no free sleep")
	var first: Dictionary = scene.capture_play_state()
	check(first.get("schema") == Codec.SCHEMA and first.get("sleepers") == [6],"schema 21 activates on actual rest")
	if not started or first.get("schema") != Codec.SCHEMA:
		scene.queue_free()
		await process_frame
		quit(1)
		return
	var raw := Codec.encode(first,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state") == first,"rest state binary roundtrip")
	check(Previous.decode(raw,1).get("status") == "incompatible","old reader rejects newer schema")
	var corrupt := raw.duplicate()
	corrupt[16] ^= 1
	check(Codec.decode(corrupt,1).get("status") == "corrupt","rest digest tamper")
	var malformed := raw.slice(0,raw.size()-Codec.DIGEST_SIZE)
	malformed.encode_s32(16,257)
	malformed.append_array(Legacy.digest(malformed))
	check(Codec.decode(malformed,1).get("status") == "corrupt","invalid count even with recomputed digest")
	for invalid in [[1],[6,6],[999],["6"],[7]]:
		var bad: Dictionary = first.duplicate(true)
		bad["sleepers"] = invalid
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad) and scene.capture_play_state() == first,"invalid sleeper rejected atomically "+str(invalid))
	var dir := ProjectSettings.globalize_path("user://oz-npc-rest-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old_store := Store.new(dir,Previous)
	check(old_store.save(legacy).get("generation") == 1,"real schema 20 generation")
	var store := Store.new(dir,Codec)
	scene.set("_outbreak_store",store)
	scene._handle_save_action("save")
	check(store.load_latest().get("generation") == 2 and store.load_latest().get("state") == first,"real F5 schema 21")
	var pos: Vector2i = sim.registry.actor_view(6)["pixel"]
	var v: Vector4i = sim.npc_needs_view(6)["values"]
	run_ticks(scene,6)
	var next: Vector4i = sim.npc_needs_view(6)["values"]
	check(sim.registry.actor_view(6)["pixel"] == pos and next == P.advance(v.x,v.y,v.z,v.w,6,P.Activity.SLEEP),"one full stationary sleep quantum, shared rates")
	run_ticks(scene,24)
	var after: Dictionary = scene.capture_play_state()
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == first and scene.simulation().npc_is_resting(6),"F9 restores actual rest")
	run_ticks(scene,30)
	check(scene.capture_play_state() == after,"deterministic rest continuation")
	# End threshold wakes automatically without schema downgrade.
	var near_end: Dictionary = first.duplicate(true)
	row(near_end,6)["energy"] = Policy.REST_END-10
	check(scene.restore_play_state(near_end),"near recovery threshold")
	body.set_physics_process(false)
	run_ticks(scene,6)
	sim = scene.simulation()
	check(not sim.npc_is_resting(6) and sim.npc_needs_view(6)["values"].z >= Policy.REST_END,"wake on recovered energy")
	var awake: Dictionary = scene.capture_play_state()
	check(awake.get("schema") == Codec.SCHEMA and awake.get("sleepers").is_empty(),"no save schema downgrade after wake")
	scene._handle_save_action("save")
	check(store.load_latest().get("generation") == 3 and store.load_latest().get("state") == awake,"empty rest record remains schema 21 on disk")
	check(scene.restore_play_state(first),"resume rest fixture")
	body.set_physics_process(false)
	sim = scene.simulation()
	var group: RefCounted = scene.get("_escort")
	var companion := Civil.new()
	companion.set_order(6,Civil.Mode.WAIT)
	group.add(companion)
	var before_order: int = sim.npc_needs_view(6)["values"].z
	run_ticks(scene,6)
	check(not sim.npc_is_resting(6) and sim.npc_needs_view(6)["values"].z <= before_order,"new escort order interrupts without sleep credit")
	check(scene.restore_play_state(first),"resume rest for critical thirst")
	body.set_physics_process(false)
	var near_thirst := first.duplicate(true)
	row(near_thirst,6)["thirst"] = Needs.RATION_TRIGGER-1
	check(scene.restore_play_state(near_thirst),"approaching critical thirst")
	body.set_physics_process(false)
	run_ticks(scene,6)
	check(not scene.simulation().npc_is_resting(6),"critical thirst wakes resident")
	check(scene.restore_play_state(first),"resume rest for threat")
	body.set_physics_process(false)
	sim = scene.simulation()
	pos = sim.registry.actor_view(6)["pixel"]
	var enemy_pos := Vector2i(pos.x,pos.y-32)
	var enemy: int = sim.registry.spawn_at(enemy_pos)
	check(enemy > 0 and sim.registry.expose(enemy) and sim.registry.advance_ticks(480) and sim.registry.actor_view(enemy)["state"] == Registry.State.TRANSFORMED,"real transformed in sight")
	var before_threat: int = sim.npc_needs_view(6)["values"].z
	run_ticks(scene,6)
	check(not sim.npc_is_resting(6) and sim.npc_needs_view(6)["values"].z <= before_threat,"real threat interrupts sleep")
	check(scene.restore_play_state(first),"resume for threat-cover route")
	body.set_physics_process(false)
	sim = scene.simulation()
	farm = scene.get("_agriculture")
	var worker: int = sim.registry.spawn_at(Vector2i(208,288))
	var pursuer: int = sim.registry.spawn_at(Vector2i(208,328))
	check(worker > 0 and pursuer > 0 and farm.planting_orders().enroll(1,worker) and sim.registry.expose(pursuer) and sim.registry.advance_ticks(480),"real resident outside door and pursuer")
	var views: Dictionary = {}
	for id in sim.registry.active_ids():
		views[id] = sim.registry.actor_view(id)
	check(sim.registry.set_threat(worker,true),"flee state set")
	var start: Vector2i = sim.registry.actor_view(worker)["pixel"]
	check(sim._npc_seek_threat_cover(worker,views),"threat-aware cover route chosen")
	var step: Vector2i = sim.registry.actor_view(worker)["pixel"]-start
	check(step.length() <= 8 and step.y < 0 and (start+step-Vector2i(208,328)).length_squared() >= (start-Vector2i(208,328)).length_squared(),"cover step is physical and never closer to threat")
	for i in range(12):
		sim._civilian_cycle()
	check(Policy.covered(sim.registry.actor_view(worker)["pixel"],0),"threat route reaches cover")
	check(sim.registry.mark_dead(pursuer),"remove rear threat")
	var blocked_worker: int = sim.registry.spawn_at(Vector2i(208,288))
	var front: int = sim.registry.spawn_at(Vector2i(208,248))
	check(blocked_worker > 0 and front > 0 and farm.planting_orders().enroll(1,blocked_worker) and sim.registry.expose(front) and sim.registry.advance_ticks(480) and sim.registry.set_threat(blocked_worker,true),"infected now obstructs entrance")
	views.clear()
	for id in sim.registry.active_ids():
		views[id] = sim.registry.actor_view(id)
	check(not sim._npc_seek_threat_cover(blocked_worker,views) and sim.registry.actor_view(blocked_worker)["pixel"] == Vector2i(208,288),"reject cover route toward perceived threat")
	# Low-level guard: an unobserved/offscreen actor cannot get sleep credit.
	var clock := Clock.new()
	var actors := Registry.new()
	var observer := Observer.new()
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1) and actors.spawn(Vector2i(3,3)) == 2 and actors.sync_active(Vector2i.ZERO),"coarse guard fixture")
	check(observer.observe(clock,actors,{2:true}) and clock.advance_ticks(6) and observer.observe(clock,actors,{2:true}) and observer.view(2)["values"].z == P.LIMIT-6,"offscreen gets no sleep credit")
	var snapshot: Dictionary = observer.snapshot()
	clock.set_paused(true)
	check(clock.advance_ticks(6) and observer.observe(clock,actors,{2:true}) and observer.snapshot() == snapshot,"paused clock grants no credit")
	clock.set_paused(false)
	check(clock.advance_ticks(12) and observer.observe(clock,actors,{2:true}) and observer.view(2)["values"].z == P.LIMIT-18,"coarse gap does not grant sleep credit")
	var store_dir := DirAccess.open(dir)
	if store_dir != null:
		for f in store_dir.get_files():
			store_dir.remove(f)
		DirAccess.remove_absolute(dir)
	scene.queue_free()
	await process_frame
	print("C02C NPC REST: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
