extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const P = preload("res://survival/physiology.gd")
const Needs = preload("res://survival/npc_needs.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Observer = preload("res://survival/npc_observer.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var clock := Clock.new()
	var actors := Registry.new()
	var observer := Observer.new()
	check(actors.configure([120,120,120,120],10000,2701),"configure")
	check(actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1),"player")
	check(actors.spawn_at(Vector2i(40,32)) == 2 and actors.spawn_at(Vector2i(48,32)) == 3 and actors.spawn(Vector2i(3,3)) == 4,"NPCs")
	check(actors.sync_active(Vector2i.ZERO) and not actors.active_ids().has(4),"active")
	check(observer.observe(clock,actors),"initial sample")
	check(observer.view(1).is_empty() and observer.view(2).get("values") == Vector4i(0,0,P.LIMIT,P.LIMIT),"initial needs")
	check(actors.move_step(2,Vector2i.RIGHT) and actors.set_threat(3,true) and clock.advance_ticks(6),"movement and threat")
	var before: Dictionary = actors.snapshot()
	check(observer.observe(clock,actors) and actors.snapshot() == before,"read only")
	check(observer.view(2).get("values") == Vector4i(12,18,P.LIMIT-12,P.LIMIT),"walking")
	check(observer.view(3).get("values") == Vector4i(6,12,P.LIMIT-6,P.LIMIT),"stationary")
	check(observer.view(3).get("intent") == Priority.Intent.FLEE,"threat priority")
	check(observer.view(4).get("values") == Vector4i(6,12,P.LIMIT-6,P.LIMIT),"coarse metabolism")
	var snap: Dictionary = observer.snapshot()
	check(observer.observe(clock,actors) and observer.snapshot() == snap,"same tick idempotent")
	clock.set_paused(true)
	check(clock.advance_ticks(60) and observer.observe(clock,actors) and observer.snapshot() == snap,"pause")
	clock.set_paused(false)
	var copy: Dictionary = observer.view(2)
	copy["values"] = Vector4i.ZERO
	check(observer.view(2).get("values") != Vector4i.ZERO,"independent view")
	check(actors.mark_dead(3) and clock.advance_ticks(6) and observer.observe(clock,actors) and observer.view(3).is_empty(),"dead excluded")
	check(actors.expose(2) and actors.advance_ticks(480) and clock.advance_ticks(480),"infection progresses")
	check(actors.actor_view(2)["state"] == Registry.State.TRANSFORMED and observer.observe(clock,actors) and observer.view(2).is_empty(),"transformed excluded")
	var needs := Needs.new()
	check(needs.restore(snap,6) and needs.snapshot() == snap,"snapshot roundtrip")
	var bad: Dictionary = snap.duplicate(true)
	bad["records"][0]["hunger"] = -1
	check(not needs.restore(bad,6) and needs.snapshot() == snap,"invalid restore atomic")
	check(not needs.advance(2,5,P.Activity.REST) and needs.snapshot() == snap,"rewind rejected")
	check(needs.advance(2,P.LIMIT*3,P.Activity.REST) and needs.view(2)["values"] == Vector4i(P.LIMIT,P.LIMIT,0,P.LIMIT),"long gap saturated")
	check(needs.advance(2,P.LIMIT*6,P.Activity.SLEEP) and needs.view(2)["values"] == Vector4i(P.LIMIT,P.LIMIT,P.LIMIT,P.LIMIT),"long sleep saturated")
	check(not needs.register_actor(2147483648,0),"ID bound")
	var fresh := Vector4i(0,0,P.LIMIT,P.LIMIT)
	check(Priority.choose(fresh,false,0,-1,true) == Priority.Intent.TASK,"routine")
	check(Priority.choose(fresh,false,0,-1,false) == Priority.Intent.REST,"rest without task")
	check(Priority.choose(Vector4i(P.LIMIT,P.LIMIT,0,0),false,100,Priority.Intent.REST,true) == Priority.Intent.WATER,"critical tie")
	check(Priority.choose(Vector4i(0,P.LIMIT*91/100,P.LIMIT*12/100,P.LIMIT),false,100,Priority.Intent.REST,true) == Priority.Intent.WATER,"critical overrides caution")
	check(Priority.choose(fresh,true,0,Priority.Intent.WATER,true) == Priority.Intent.FLEE,"immediate threat")
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	check(scene.simulation().npc_needs_view(6).is_empty(),"legacy simulation off")
	check(scene._enable_shelter(),"enable Shelter observer")
	var simulation: RefCounted = scene.simulation()
	var start: Dictionary = simulation.npc_needs_view(6)
	check(not start.is_empty(),"initial Shelter sample")
	for i in range(12):
		scene._physics_process(0.0)
	var end: Dictionary = simulation.npc_needs_view(6)
	check(not end.is_empty() and end["tick"] > start["tick"] and end["values"].x > start["values"].x,"real simulation updates needs")
	scene.queue_free()
	await process_frame
	print("C02C NPC OBSERVER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
