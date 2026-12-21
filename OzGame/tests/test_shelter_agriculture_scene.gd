extends SceneTree
const NpcCodec = preload("res://shelter/npc_codec.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/treatment_codec.gd")
const Checkpoint = preload("res://shelter/treatment_checkpoint.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const CELL := Vector3i(10,3,0)
const TARGET := Vector2i(336,80)
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func walk_to(actors: RefCounted,target: Vector2i,body: CharacterBody2D = null) -> bool:
	for i in range(256):
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		if pixel == target:
			return true
		var delta := target-pixel
		var step := Vector2i(clampi(delta.x,-8,8),0) if delta.x != 0 else Vector2i(0,clampi(delta.y,-8,8))
		if not actors.sync_player_position(pixel+step,0):
			return false
		if body != null:
			body.position = Vector2(pixel+step)
	return false

# In headless, the mouse cannot be warped. Verify the real handler captures
# the sampled cursor, then set only that sample to the deterministic tile.
func queue_crop(scene: Node,key: int,cell: Vector3i) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	var pixel: Vector2 = scene.get_global_mouse_position()
	var sampled := Vector3i(floori(pixel.x/32),floori(pixel.y/32),scene.get("_floor"))
	scene._unhandled_key_input(event)
	var pending: Dictionary = scene.get("_shelter_pending")
	if pending.get("key") != key or pending.get("cell") != sampled:
		return false
	scene.set("_shelter_pending",{"key":key,"cell":cell})
	return true

# Historical schema-16 fixture, with stock paid before staging the grown row.
# No live scene time jump and no direct production credit.
func ripe_state() -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	if not clock.restore({"schema":1,"day_index":4,"tick_of_day":0}) or not actors.configure([120,120,120,120],10000,2701) or not actors.configure_combat(12,20,10,6) or actors.spawn_at(Vector2i(32,32)) != 1 or not actors.bind_player(1) or not actors.sync_active(Vector2i.ZERO):
		return {}
	if not regions.configure(actors,50,40,30,80) or not controller.configure(actors,120,120,12,120) or not sim.configure(clock,actors,regions,controller) or not site.configure(actors) or not sim.attach_shelter(site) or not bases.configure(actors):
		return {}
	var survival: RefCounted = Policy.build(clock,actors,Policy.TREATMENT_VERSION)
	if survival == null or not survival.take(1,"water",1) or not walk_to(actors,Policy.SEED_SOURCE_PIXEL) or not survival.take(4,"seed",1) or not walk_to(actors,Vector2i(64,80)) or not walk_to(actors,Vector2i(64,80)) or not walk_to(actors,TARGET) or bases.create_base(Rect2i(8,0,4,4)) != 1:
		return {}
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	if upkeep == null or not sim.attach_maintenance(upkeep,survival) or not survival.transfer_base_stock(1,"seed",1,true) or not survival.transfer_base_stock(1,"water",1,true):
		return {}
	var grid: RefCounted = survival.create_power(bases)
	var farm: RefCounted = survival.create_agriculture(bases,site)
	if grid == null or farm == null or not sim.attach_power(grid,survival) or not sim.attach_agriculture(farm,survival) or not survival.plant_crop(1,CELL):
		return {}
	var historical: Dictionary = farm.snapshot()
	historical["plots"][0]["planted_day"] = 0
	historical["plots"][0]["growth"] = 3
	if not farm.restore(historical):
		return {}
	return Checkpoint.capture(sim,survival,site,bases,upkeep,grid,farm,{"id":1,"position":Vector2(TARGET),"zoom":2})

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"shelter profile")
	var dir_path := ProjectSettings.globalize_path("user://oz-agriculture-scene-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(dir_path,NpcCodec)
	scene.set("_outbreak_store",store)
	var actors: RefCounted = scene.simulation().registry
	var survival: RefCounted = scene.get("_survival")
	check(walk_to(actors,Vector2i(32,32),body) and survival.take(1,"water",3),"collect water")
	check(scene.has_node("Actors/SurvivalLoot_4") and scene.get_node("Actors/SurvivalLoot_4").visible_items() == ["seed"],"dedicated seed source visible")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL,body) and scene._survival_command(KEY_G) and scene._survival_command(KEY_G) and scene._survival_command(KEY_G),"actual G collects seeds")
	check(survival.status_view()["pack"]["counts"].get("seed",0) == 3,"independent seed item")
	check(walk_to(actors,Vector2i(32,32),body),"return from seed cache")
	check(walk_to(actors,Vector2i(64,32),body) and survival.take(2,"wood",2) and survival.take(2,"scrap",1),"construction supplies")
	check(walk_to(actors,Vector2i(64,80),body) and walk_to(actors,TARGET,body) and scene._shelter_command(KEY_B,CELL),"claim natural terrain")
	for i in range(7):
		scene._shelter_command(KEY_7,CELL)
	check(scene.get("_stock_index") == 7 and scene.get_node("HUD/OutbreakStatus").text.contains("Sementes"),"seed stock selector")
	check(scene._shelter_command(KEY_8,CELL) and scene._shelter_command(KEY_8,CELL) and scene._shelter_command(KEY_8,CELL) and scene._shelter_command(KEY_9,CELL) and scene._shelter_command(KEY_8,CELL),"real stock UI deposits and withdraws seeds")
	check(survival.status_view()["pack"]["counts"].get("seed",0) == 0 and survival.transfer_base_stock(1,"water",3,true),"deposit water; seed stock conserved")
	var projection: Node2D = scene.get_node("ShelterCrops")
	var farm: RefCounted = scene.get("_agriculture")
	check(queue_crop(scene,KEY_J,CELL) and scene.capture_play_state().is_empty(),"queued plant key, pending save veto")
	scene._physics_process(0.0)
	check(farm.has_plot(CELL) and projection.visible_count() == 1 and scene.get("_maintenance").stock_view(1)["counts"] == {"seed":2,"water":2},"plant and projection")
	check(queue_crop(scene,KEY_K,CELL),"queued water key")
	scene._physics_process(0.0)
	check(farm.plot_view(CELL)["moisture"] == 4 and scene.get("_maintenance").stock_view(1)["counts"] == {"seed":2,"water":1},"water and stock")
	check(queue_crop(scene,KEY_M,CELL),"queued harvest key")
	scene._physics_process(0.0)
	check(farm.has_plot(CELL) and not scene._shelter_command(KEY_4,CELL),"immature crop and blocked construction")
	var hud: Label = scene.get_node("HUD/OutbreakStatus")
	var footer: Label = scene.get_node("HUD/Location")
	check(hud.text.contains("J plantar") and hud.text.contains("K regar") and hud.text.contains("M colher") and hud.position.x+hud.get_minimum_size().x <= scene.get_viewport().get_visible_rect().size.x and hud.position.y+hud.get_minimum_size().y <= footer.position.y,"HUD controls fit")
	await physics_frame
	await physics_frame
	check(not body.test_move(body.global_transform,Vector2(0,64)),"crop non-colliding")
	check(projection.sync_view(farm.snapshot()["plots"],1) and projection.visible_count() == 0 and projection.sync_view(farm.snapshot()["plots"],0) and projection.visible_count() == 1,"floor-specific projection")
	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var saved: Dictionary = scene.capture_play_state()
	check(saved.get("schema") == 20 and saved["world"].get("schema") == 16 and store.load_latest().get("state") == saved,"queued F5 with plot")
	check(scene._shelter_command(KEY_N,CELL) and not scene._shelter_command(KEY_K,CELL),"abandoned plot controls")
	var before: Dictionary = scene.capture_play_state()
	var bad: Dictionary = saved.duplicate(true)
	bad["world"]["agriculture_state"]["agriculture"]["plots"][0]["moisture"] = 100
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before and projection.visible_count() == 1,"atomic rejected save")
	scene.set("_pending_save_action","load")
	scene._physics_process(0.0)
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved and projection.visible_count() == 1 and scene.get("_shelter").crop_occupied(CELL),"queued F9 restores crop and construction guard")
	check(not scene._shelter_command(KEY_4,CELL),"restored guard blocks build")
	var historical := ripe_state()
	check(not historical.is_empty() and scene.restore_play_state(historical),"load mature fixture")
	body.set_physics_process(false)
	check(queue_crop(scene,KEY_M,CELL),"mature harvest key")
	scene._physics_process(0.0)
	check(not scene.get("_agriculture").has_plot(CELL) and projection.visible_count() == 0 and scene.get("_maintenance").stock_view(1)["counts"] == {"food_fresh":3,"seed":2},"mature harvest updates stock and projection")
	check(not scene._shelter_command(KEY_M,CELL),"no repeat")
	actors = scene.simulation().registry
	survival = scene.get("_survival")
	check(scene.has_node("Actors/SurvivalLoot_5") and scene.get_node("Actors/SurvivalLoot_5").visible_items() == ["seed_carrot","seed_corn"],"separate variety cache visible")
	check(walk_to(actors,Vector2i(96,80),body) and survival.take(3,"wood",1) and walk_to(actors,Vector2i(32,80),body) and walk_to(actors,Policy.VARIETY_SOURCE_PIXEL,body) and scene._survival_command(KEY_G),"fuel and G collects both varieties")
	check(survival.status_view()["pack"]["counts"].get("seed_carrot",0) == 1 and survival.status_view()["pack"]["counts"].get("seed_corn",0) == 1,"both seeds collected")
	check(walk_to(actors,Vector2i(32,32),body) and survival.take(1,"water",1) and walk_to(actors,Vector2i(64,32),body) and walk_to(actors,Vector2i(64,80),body) and walk_to(actors,TARGET,body),"return with water")
	for i in range(8):
		scene._shelter_command(KEY_7,CELL)
	check(scene.get("_stock_index") == 8 and scene._shelter_command(KEY_8,CELL) and survival.transfer_base_stock(1,"water",1,true),"carrot seed and water deposited")
	var select := InputEventKey.new()
	select.physical_keycode = KEY_C
	select.pressed = true
	scene._unhandled_key_input(select)
	check(scene.get("_shelter_pending").get("key") == KEY_C and scene.get("_shelter_pending").get("cell") == scene._player_base_cell(),"queued C uses local selection")
	scene._physics_process(0.0)
	check(scene.get("_crop_index") == 1 and hud.text.contains("C Cenoura"),"carrot selected")
	check(queue_crop(scene,KEY_J,CELL),"queued carrot plant")
	scene._physics_process(0.0)
	check(scene.get("_agriculture").plot_view(CELL).get("seed_id") == "seed_carrot" and projection.visible_count() == 1,"species-aware plot and projection")
	check(scene._shelter_command(KEY_C,CELL) and scene.get("_crop_index") == 2,"corn selected")
	check(scene._shelter_command(KEY_C,CELL) and scene.get("_crop_index") == 0,"selection wraps")
	check(survival.transfer_base_stock(1,"wood",1,true) and scene._shelter_command(KEY_7,CELL) and scene._shelter_command(KEY_7,CELL) and scene.get("_stock_index") == 10,"select harvest food and store fuel")
	var drying := InputEventKey.new()
	drying.physical_keycode = KEY_V
	drying.pressed = true
	scene._unhandled_key_input(drying)
	check(scene.get("_shelter_pending").get("key") == KEY_V and scene.get("_shelter_pending").get("cell") == scene._player_base_cell(),"queued V uses local base")
	scene._physics_process(0.0)
	var stock: Dictionary = scene.get("_maintenance").stock_view(1)
	check(stock["counts"].get("food_fresh",0) == 1 and stock["counts"].get("food_dried",0) == 1 and not stock["counts"].has("wood") and stock["freshness"]["food_dried"][239] == 1,"preservation paid through live command")
	check(not scene._shelter_command(KEY_V,CELL) and scene._shelter_command(KEY_9,CELL),"no free repeat; withdraw fresh food")
	check(scene._survival_command(KEY_1) and not survival.status_view()["pack"]["counts"].has("food_fresh"),"1 eats perishable food")
	check(hud.text.contains("V secar") and hud.position.x+hud.get_minimum_size().x <= scene.get_viewport().get_visible_rect().size.x and hud.position.y+hud.get_minimum_size().y <= footer.position.y,"food controls and lot status fit HUD")

	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var variety_save: Dictionary = scene.capture_play_state()
	check(not variety_save.is_empty() and store.load_latest().get("state") == variety_save,"variant save")
	scene.set("_pending_save_action","load")
	scene._physics_process(0.0)
	body.set_physics_process(false)
	check(scene.capture_play_state() == variety_save and scene.get("_agriculture").plot_view(CELL).get("seed_id") == "seed_carrot","variant F9 restores exact species")

	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(dir_path)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(dir_path)
	print("OZ_SHELTER_AGRICULTURE_SCENE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_AGRICULTURE_SCENE_PASS")
	quit(0 if failures == 0 else 1)
