extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Codec = preload("res://shelter/auto_repair_codec.gd")
const Previous = preload("res://shelter/auto_farm_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Route = preload("res://shelter/auto_farm_route.gd")
const Placement = preload("res://shelter/placement.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Civil = preload("res://shelter/companion.gd")
const A := Vector3i(10,3,0)
const B := Vector3i(11,3,0)
const C := Vector3i(12,3,0)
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
	check(scene._enable_shelter(),"enable shelter")
	for id in range(2,10):
		scene.simulation().registry.mark_dead(id)
	var survival: RefCounted = scene.get("_survival")
	var bases: RefCounted = scene.get("_bases")
	check(survival.take(1,"water",3) and walk_player(scene,Vector2i(32,80)) and survival.take(4,"seed",3),"real supplies")
	check(bases.create_base(Rect2i(0,0,16,12))==1 and survival.transfer_base_stock(1,"seed",3,true) and survival.transfer_base_stock(1,"water",3,true),"base stock")
	return scene


func _run() -> void:
	var scene := fixture()
	var maintenance: RefCounted = scene.get("_maintenance")
	var legacy: Dictionary = scene.capture_play_state()
	check(not maintenance.worker_repair_enabled(1),"default disabled")
	check(not maintenance.toggle_worker_repair(99),"unknown base denied")
	check(scene._shelter_command(KEY_F6,A) and scene._shelter_command(KEY_F12,A),"F12 opt-in")
	check(maintenance.worker_repair_enabled(1),"base enabled")
	var state: Dictionary = scene.capture_play_state()
	check(state.get("schema")==24 and state.get("repair_bases")==[1],"schema 24 authorization")
	var raw := Codec.encode(state,1)
	check(not raw.is_empty() and Codec.decode(raw,1).get("state")==state,"binary roundtrip")
	if not raw.is_empty():
		check(Previous.decode(raw,1).get("status")=="incompatible","previous reader rejects newer schema")
		raw[16] ^= 1
		check(Codec.decode(raw,1).get("status")=="corrupt","digest protection")
	for ids in [[99],[1,1],[1.0],[],[-1]]:
		var bad := state.duplicate(true)
		bad["repair_bases"] = ids
		check(Codec.encode(bad,1).is_empty() and not scene.restore_play_state(bad),"reject invalid policy "+str(ids))
		check(scene.capture_play_state()==state,"atomic rejection")
	check(scene.restore_play_state(legacy),"legacy restore")
	check(not scene.get("_maintenance").worker_repair_enabled(1),"legacy disabled")
	check(scene.restore_play_state(state),"restore schema 24")
	check(scene.get("_maintenance").worker_repair_enabled(1),"restored enabled")
	check(scene._base_command(KEY_N),"abandon base")
	check(not scene.get("_maintenance").worker_repair_enabled(1),"abandon revokes")
	scene.queue_free()
	await process_frame
	print("AUTO REPAIR POLICY: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
