extends SceneTree
const NpcCodec = preload("res://shelter/npc_codec.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/treatment_codec.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func walk_to(scene: Node,target: Vector2i) -> bool:
	var actors: RefCounted = scene.simulation().registry
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target-pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
		body.position = Vector2(pixel)
	return false

func queue_key(scene: Node,key: int) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	scene._unhandled_key_input(event)
	var pending: Dictionary = scene.get("_shelter_pending")
	return pending.get("key") == key

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"isolated playable profile")
	var directory := ProjectSettings.globalize_path("user://oz-water-scene-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,NpcCodec)
	scene.set("_outbreak_store",store)
	check(scene._shelter_command(KEY_B,Vector3i.ZERO),"claim first base")
	var survival: RefCounted = scene.get("_survival")
	var farm: RefCounted = scene.get("_agriculture")
	check(not scene._shelter_command(KEY_Z,scene._player_base_cell()) and not scene._shelter_command(KEY_X,scene._player_base_cell()),"no free collector or auto toggle")
	check(walk_to(scene,Vector2i(64,32)) and survival.take(2,"wood",2) and survival.take(2,"cloth",1),"source 2")
	check(walk_to(scene,Vector2i(64,80)) and walk_to(scene,Vector2i(96,80)) and survival.take(3,"stone",1),"source 3")
	check(survival.transfer_base_stock(1,"wood",2,true) and survival.transfer_base_stock(1,"cloth",1,true) and survival.transfer_base_stock(1,"stone",1,true),"local paid materials")
	for key in [KEY_Z,KEY_X]:
		check(queue_key(scene,key) and scene.capture_play_state().is_empty(),"queued physical key %d" % key)
		scene._physics_process(0.0)
	var row: Dictionary = farm.collector_view(1)
	check(row["reserve"] == 0 and row["requested"] and not row["enabled"],"requested, no invented water")
	check(scene.get("_maintenance").stock_view(1)["counts"].is_empty(),"exact debit")
	check(not scene._shelter_command(KEY_Z,scene._player_base_cell()),"duplicate install refused")
	var hud: Label = scene.get_node("HUD/OutbreakStatus")
	var footer: Label = scene.get_node("HUD/Location")
	var viewport_size: Vector2 = scene.get_viewport().get_visible_rect().size
	check(hud.text.contains("Z chuva 0/12") and hud.text.contains("X:on~"),"HUD indicates pending and reserve")
	check(hud.position.x+hud.get_minimum_size().x <= viewport_size.x and hud.position.y+hud.get_minimum_size().y <= footer.position.y,"HUD fits")
	check(walk_to(scene,Vector2i(160,80)) and not scene._shelter_command(KEY_X,scene._player_base_cell()),"remote toggle refused")
	check(walk_to(scene,Vector2i(96,80)),"return")
	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var saved: Dictionary = scene.capture_play_state()
	check(saved.get("schema") == 20 and saved["world"].get("schema") == 16 and store.load_latest().get("state") == saved,"F5 exact reservoir")
	check(scene._shelter_command(KEY_X,scene._player_base_cell()) and not farm.collector_view(1)["requested"],"switch changes")
	check(scene._shelter_command(KEY_N,scene._player_base_cell()) and not scene._shelter_command(KEY_X,scene._player_base_cell()),"abandoned controls denied")
	var before: Dictionary = scene.capture_play_state()
	var bad: Dictionary = saved.duplicate(true)
	bad["world"]["agriculture_state"]["agriculture"]["collectors"][0]["reserve"] = 99
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before,"invalid reserve load atomic")
	scene.set("_pending_save_action","load")
	scene._physics_process(0.0)
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved and scene.get("_agriculture").collector_view(1)["requested"],"F9 entire reservoir and base")
	check(scene.simulation().registry.mark_dead(1),"death fixture")
	scene._physics_process(0.0)
	scene._handle_save_action("save")
	check(scene.player_dead() and store.load_latest().get("generation") == 1,"death cannot overwrite")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(not scene.player_dead() and scene.capture_play_state() == saved,"load from death")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_WATER_SCENE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_WATER_SCENE_PASS")
	quit(0 if failures == 0 else 1)
