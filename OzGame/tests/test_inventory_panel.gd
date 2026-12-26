extends SceneTree
const PanelScript = preload("res://presentation/inventory_panel.gd")
const Scene = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ",label)
	else:
		failed += 1
		push_error(label)

func key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func _run() -> void:
	var preview := PanelScript.compose({"schema":3,"mass_limit_g":12000,"volume_limit_ml":16000,"counts":{"food":2,"water":1,"wood":1,"seed":2,"unknown":10},"freshness":{}})
	check(preview.rows.size() == 4 and preview.mass_g == 2120 and preview.volume_ml == 2890,"catalog order and exact mass/volume")
	check(preview.rows[0].id == "food" and preview.rows[3].id == "seed","stable known item order")
	var thermal := PanelScript.compose({"schema":3,"counts":{"food_carrot":1},"freshness":{"food_carrot":[0,0,1]}})
	check(thermal.rows[0].freshness == "Validade: 6h sem refrig.","oldest thermal lot projected")
	check(PanelScript.use_text("wood").is_empty() and PanelScript.use_text("bandage") == "USAR BANDAGEM","only supported actions")
	var store := Store.new(ShelterStore.DIRECTORY,Codec)
	check(store.load_latest().status == "missing","isolated save profile")
	change_scene_to_packed(Scene)
	await scene_changed
	var game = current_scene
	var panel = game._inventory_panel
	if panel == null:
		push_error("No inventory panel")
		quit(1)
		return
	check(not paused and not panel.is_open(),"inventory initially closed")
	game._escort.contact = 2
	check(not panel.open(),"conversation retains Tab")
	game._escort.contact = 0
	game._escort.panel = true
	check(not panel.open(),"group context retained")
	game._escort.panel = false
	game._community_open = true
	check(not panel.open(),"community context retained")
	game._community_open = false
	game._pending_save_action = "save"
	check(not panel.open(),"pending save blocks inventory")
	game._pending_save_action = ""
	check(game._pause_menu.open() and not panel.open(),"pause owns its modal")
	game._pause_menu.close()
	panel._input(key(KEY_TAB))
	check(panel.is_open() and paused and panel._view.rows.is_empty(),"Tab opens real empty inventory")
	var before: Dictionary = game.capture_play_state()
	for i in range(5):
		await physics_frame
	check(not before.is_empty() and game.capture_play_state() == before,"world and checkpoint freeze while browsing")
	check(not game._pause_menu.open(),"pause cannot stack over inventory")
	check(not game.inventory_use("water"),"empty pack cannot consume")
	panel._input(key(KEY_ESCAPE))
	check(not panel.is_open() and not paused,"Escape closes inventory safely")
	# Use the normal collection authority at the initial supply source.
	var actors: RefCounted = game.simulation().registry
	var pos: Vector2i = actors.actor_view(1).pixel
	while pos != Vector2i(32,32):
		var delta := Vector2i(32,32)-pos
		pos += Vector2i(clampi(delta.x,-8,8),clampi(delta.y,-8,8))
		if not actors.sync_player_position(pos,0):
			push_error("Could not reach source")
			quit(1)
			return
		game._player.position = Vector2(pos)
	check(game._survival.take(1,"food",2) and game._survival.take(1,"water",1) and game._survival.take(1,"bandage",1),"collect existing supplies")
	for i in range(4):
		await physics_frame
	check(game._survival.status_view().needs.hunger > 0,"real survival need available")
	check(panel.open() and panel._view.rows.size() == 3,"pack contents rendered")
	check(panel._view.mass_g == 1150 and panel._view.volume_ml == 1450,"actual cargo limits and totals")
	panel._select_filter(2)
	check(panel._slot_buttons.size() == 1,"medical category filter")
	panel._select_filter(4)
	check(panel._slot_buttons.is_empty(),"empty category")
	panel._select_filter(1)
	panel._select_item("food")
	check(not panel._use.disabled and panel._use.text == "COMER","selected food enables real command")
	var tick: int = game._clock.tick_of_day()
	panel._use_selected()
	check(game.inventory_pack_view().counts.food == 1 and game._clock.tick_of_day() == tick,"one item consumed without advancing time")
	check(panel._view.mass_g == 850 and panel._notice.text == "Item utilizado.","successful debit refreshes live cargo")
	var after: Dictionary = game.capture_play_state()
	panel._use_selected()
	check(game.capture_play_state() == after and game.inventory_pack_view().counts.food == 1,"satiated consumption refuses and preserves state")
	panel._select_filter(2)
	panel._select_item("bandage")
	panel._use_selected()
	check(game.inventory_pack_view().counts.bandage == 1,"unnecessary bandage not consumed")
	check(not game.inventory_use("wood"),"unsupported material action refused")
	panel._input(key(KEY_TAB))
	check(not paused and not game.inventory_use("water"),"Tab releases pause; hidden command denied")
	check(store.load_latest().status == "missing","inventory never writes a checkpoint")
	print("OZ_INVENTORY: %d/%d PASS" % [passed,passed+failed])
	quit(0 if failed == 0 else 1)
