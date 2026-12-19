extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/food_codec.gd")
const FoodCheckpoint = preload("res://shelter/food_checkpoint.gd")
const VarietyCodec = preload("res://shelter/variety_codec.gd")
const VarietyCheckpoint = preload("res://shelter/variety_checkpoint.gd")
const SeedCodec = preload("res://shelter/seed_codec.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const AgricultureCodec = preload("res://shelter/agriculture_codec.gd")
const PowerCodec = preload("res://shelter/power_codec.gd")
const ReinforcementCodec = preload("res://shelter/reinforcement_codec.gd")
const MaintenanceCodec = preload("res://shelter/maintenance_codec.gd")
const BaseCodec = preload("res://shelter/base_codec.gd")
const OldCodec = preload("res://shelter/play_codec.gd")
const Placement = preload("res://shelter/placement.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func walk_to(scene: Node, target: Vector2i) -> bool:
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

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene.capture_play_state().get("schema") == 3, "legacy default")
	check(scene._enable_shelter() and not scene._enable_survival() and not scene._enable_shelter(), "isolated opt-in")
	var directory := ProjectSettings.globalize_path("user://oz-shelter-scene-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,Codec)
	scene.set("_outbreak_store",store)
	var start: Dictionary = scene.capture_play_state()
	var variety_start: Dictionary = FoodCheckpoint.split(start)["legacy"]
	var seed_start: Dictionary = VarietyCheckpoint.split(variety_start)["legacy"]
	var old_start: Dictionary = SeedCheckpoint.split(seed_start)["legacy"]
	check(start.get("schema") == 13 and old_start["agriculture"]["plots"].is_empty() and old_start["power_state"]["power"]["grids"].is_empty() and old_start["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["shelter"]["structures"].is_empty() and old_start["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["territory"]["bases"].is_empty() and old_start["power_state"]["reinforcement_state"]["maintenance_state"]["maintenance"]["stocks"].is_empty() and old_start["power_state"]["reinforcement_state"]["reinforced"].is_empty(), "initial shelter state")
	var old_store = Store.new(directory,OldCodec)
	check(old_store.save(old_start["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["shelter"]).get("generation") == 1, "legacy fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start, "scene migrates schema 5 without mutation")
	var base_store = Store.new(directory,BaseCodec)
	check(base_store.save(old_start["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]).get("generation") == 2,"schema 6 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 6 without mutation")
	var maintenance_store = Store.new(directory,MaintenanceCodec)
	check(maintenance_store.save(old_start["power_state"]["reinforcement_state"]["maintenance_state"]).get("generation") == 3,"schema 7 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 7 without mutation")
	var reinforcement_store = Store.new(directory,ReinforcementCodec)
	check(reinforcement_store.save(old_start["power_state"]["reinforcement_state"]).get("generation") == 4,"schema 8 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 8 without mutation")
	var power_store = Store.new(directory,PowerCodec)
	check(power_store.save(old_start["power_state"]).get("generation") == 5,"schema 9 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 9 without mutation")
	var agriculture_store = Store.new(directory,AgricultureCodec)
	check(agriculture_store.save(old_start).get("generation") == 6,"schema 10 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 10 without mutation")
	var seed_store = Store.new(directory,SeedCodec)
	check(seed_store.save(seed_start).get("generation") == 7,"schema 11 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 11 without mutation")
	var variety_store = Store.new(directory,VarietyCodec)
	check(variety_store.save(variety_start).get("generation") == 8,"schema 12 fixture save")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(scene.capture_play_state() == start,"scene migrates schema 12 without mutation")
	check(scene._shelter_command(KEY_B,Vector3i(0,0,0)), "first local base")
	check(scene.get("_bases").active_id() == 1, "first base selected")
	var survival: RefCounted = scene.get("_survival")
	check(walk_to(scene,Vector2i(64,32)), "reach source")
	check(survival.take(2,"wood",4) and survival.take(2,"scrap",2), "collect real construction supplies")
	check(walk_to(scene,Vector2i(64,80)) and walk_to(scene,Vector2i(96,80)),"reach additional source")
	check(survival.take(3,"wood",1) and survival.take(3,"scrap",2),"reinforcement materials")
	check(walk_to(scene,Vector2i(336,80)), "walk to site")
	var cell := Vector3i(10,3,0)
	scene.set("_shelter_pending",{"key":KEY_B,"cell":cell})
	scene._physics_process(0.0)
	check(scene.get("_bases").active_id() == 2 and scene.get("_bases").base_view(1)["claimed"], "queued second base retains first")
	check(scene._shelter_command(KEY_N,cell) and scene.get("_bases").active_id() == 0, "local abandonment")
	check(scene._shelter_command(KEY_B,cell) and scene.get("_bases").active_id() == 2, "reoccupation")
	var site: RefCounted = scene.get("_shelter")
	var projection: Node2D = scene.get_node("ShelterStructures")
	check(not scene._shelter_command(KEY_6,Vector3i(20,20,0)), "distant build rejected")
	scene.set("_shelter_pending",{"key":KEY_6,"cell":cell})
	check(scene.capture_play_state().is_empty(), "pending command not saved")
	scene._physics_process(0.0)
	check(site.durability_view().get(cell,{}).get("hp") == 150 and projection.visible_count() == 1, "queued gate construction")
	var revision: int = site.geometry_revision()
	check(revision > 0 and scene.get("_shelter_revision") == revision, "projection revision aligned")
	var cursor: Node2D = scene.get_node("ShelterCursor")
	cursor.show_cell(cell,site.structure_view(cell),true)
	check(cursor.visible and cursor.position == Vector2(Placement.center(cell)), "cursor presentation")
	check(survival.status_view()["pack"]["counts"] == {"wood":2,"scrap":2}, "paid materials")
	check(scene._shelter_command(KEY_7,cell) and scene.get("_stock_index") == 1,"select stock item")
	for i in range(13):
		scene._shelter_command(KEY_7,cell)
	check(scene.get("_stock_index") == 0,"selection wraps")
	scene.set("_shelter_pending",{"key":KEY_8,"cell":cell})
	scene._physics_process(0.0)
	check(survival.status_view()["pack"]["counts"] == {"wood":1,"scrap":2} and scene.get("_maintenance").stock_view(2)["counts"] == {"wood":1},"queued stock deposit")
	check(scene._shelter_command(KEY_9,cell) and survival.status_view()["pack"]["counts"] == {"wood":2,"scrap":2},"stock withdrawal")
	check(scene._shelter_command(KEY_8,cell),"return stock")
	await physics_frame
	await physics_frame
	check(body.test_move(body.global_transform,Vector2(0,64)), "closed physical obstacle")
	check(scene._shelter_command(KEY_T,cell), "open gate")
	check(site.geometry_revision() == revision+1, "gate invalidates geometry")
	revision = site.geometry_revision()
	await physics_frame
	await physics_frame
	check(not body.test_move(body.global_transform,Vector2(0,64)), "open physical passage")
	check(site.damage_structure(cell,35), "damage fixture")
	check(site.geometry_revision() == revision and site.structure_view(cell)["hp"] == 115, "HP-only changes do not rebuild colliders")
	cursor.show_cell(cell,site.structure_view(cell),true)
	check(cursor.get("_row")["hp"] == 115, "cursor reflects damaged HP")
	cursor.show_cell(cell,{},false)
	check(not cursor.visible, "inactive cursor hidden")
	scene.set("_shelter_pending",{"key":KEY_U,"cell":cell})
	scene._physics_process(0.0)
	check(site.structure_view(cell).get("reinforced",false) and site.structure_view(cell)["hp"] == 115,"queued reinforcement without healing")
	check(site.geometry_revision() == revision and survival.status_view()["pack"]["counts"].is_empty(),"no free materials or geometry rebuild")
	check(not scene._shelter_command(KEY_U,cell) and not scene._shelter_command(KEY_8,cell),"duplicate upgrade and empty pack denied")
	check(not scene._shelter_command(KEY_R,cell), "repair requires scrap")
	cursor.show_cell(cell,site.structure_view(cell),true)
	check(cursor.get("_row").get("reinforced",false),"cursor shows reinforcement")
	check(scene._shelter_command(KEY_T,cell), "close gate")
	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var saved: Dictionary = scene.capture_play_state()
	check(not saved.is_empty() and store.load_latest().get("state") == saved, "queued F5 schema 13")
	check(scene._shelter_command(KEY_9,cell),"change stock after save")
	check(scene._shelter_command(KEY_N,cell) and not scene._shelter_command(KEY_8,cell) and scene._shelter_command(KEY_T,cell) and site.damage_structure(cell,200), "change territory and world after save")
	scene._physics_process(0.0)
	check(projection.visible_count() == 0, "destroyed structure removed")
	var before: Dictionary = scene.capture_play_state()
	var bad: Dictionary = saved.duplicate(true)
	bad["agriculture_state"]["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["shelter"]["structures"][cell]["hp"] = 999
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before, "invalid load atomic")
	bad = saved.duplicate(true)
	bad["agriculture_state"]["power_state"]["reinforcement_state"]["maintenance_state"]["bases"]["territory"]["active_id"] = 999
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before, "invalid territory load atomic")
	bad = saved.duplicate(true)
	bad["agriculture_state"]["power_state"]["reinforcement_state"]["maintenance_state"]["maintenance"]["stocks"][0]["inventory"]["counts"]["wood"] = 999
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before,"invalid stock load atomic")
	bad = saved.duplicate(true)
	bad["agriculture_state"]["power_state"]["reinforcement_state"]["reinforced"].append(cell)
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before,"invalid reinforcement load atomic")
	scene.set("_pending_save_action","load")
	scene._physics_process(0.0)
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved and projection.visible_count() == 1, "queued F9 restores world and projection")
	check(scene.get("_shelter").structure_view(cell).get("reinforced",false),"F9 restores reinforcement")
	check(scene.get("_shelter_revision") == scene.get("_shelter").geometry_revision(), "restored revision refreshed")
	check(scene.get("_bases").active_id() == 2 and scene.get("_bases").base_view(1)["claimed"], "territory restored")
	check(scene.get("_maintenance").stock_view(2)["counts"] == {"wood":1} and scene.get("_survival").status_view()["pack"]["counts"].is_empty(),"F9 restores stock and pack")
	await physics_frame
	await physics_frame
	check(body.test_move(body.global_transform,Vector2(0,64)), "restored closed collider")
	check(scene.get_node("HUD/OutbreakStatus").text.contains("6 portão") and scene.get_node("HUD/OutbreakStatus").text.contains("8 guardar") and scene.get_node("HUD/OutbreakStatus").text.contains("U reforçar"), "HUD commands")
	var hud: Label = scene.get_node("HUD/OutbreakStatus")
	var footer: Label = scene.get_node("HUD/Location")
	var viewport_size: Vector2 = scene.get_viewport().get_visible_rect().size
	check(hud.position.x+hud.get_minimum_size().x <= viewport_size.x and hud.position.y+hud.get_minimum_size().y <= footer.position.y,"HUD fits above footer")
	check(scene.simulation().registry.mark_dead(1), "death fixture")
	scene._physics_process(0.0)
	scene._handle_save_action("save")
	check(scene.player_dead() and store.load_latest().get("generation") == 9, "death cannot overwrite")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(not scene.player_dead() and scene.capture_play_state() == saved, "F9 from death")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_SCENE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_SCENE_PASS")
	quit(0 if failures == 0 else 1)
