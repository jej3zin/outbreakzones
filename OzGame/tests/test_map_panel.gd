extends SceneTree
const Data = preload("res://presentation/map_data.gd")
const Scene = preload("res://outbreak/outbreak.tscn")
const Terrain = preload("res://world/terrain.gd")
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
	var data = Data.new()
	check(data.visited_count() == 0 and data.chart().get_pixel(128,128).to_html() == Data.UNKNOWN.to_html(),"initial undiscovered chart")
	data.track(Vector2.ZERO)
	var rev: int = data.revision
	data.track(Vector2(20,20))
	check(data.visited_count() == 1 and data.revision == rev,"no duplicate chunk or revision")
	var image: Image = data.chart()
	check(image.get_size() == Vector2i(256,256),"bounded 256x256 chart")
	check(image.get_pixel(128,128).to_html() == Data.COLORS[Terrain.Terrain.ROAD].to_html(),"real tile from world")
	check(image.get_pixel(135,135).to_html() in [Color("#9c856a").to_html(),Color("#b09b77").to_html()],"real building footprint")
	check(image.get_pixel(127,128).to_html() == Data.UNKNOWN.to_html(),"adjacent unvisited region remains unknown")
	data.track(Vector2(-1,0))
	check(data.visited_count() == 2 and data.known(Vector2(-500,20)),"negative coordinate chunk")
	data.track(Vector2(Terrain.MAX_PIXEL,0))
	data.track(Vector2(NAN,0))
	check(data.visited_count() == 2,"invalid positions do not discover")
	check(data.set_waypoint(Vector2(30,40)) and data.waypoint == Vector2(30,40),"destination in explored area")
	check(not data.set_waypoint(Vector2(600,40)) and data.waypoint == Vector2(30,40),"unknown destination rejected without replacing marker")
	data.clear_waypoint()
	check(data.waypoint == null,"clear marker")
	check(Data.clamp_origin(Vector2(-9999,9999),1024) == Vector2(-2048,1024),"pan clamp world boundary")
	var projected := Data.world_to_surface(Vector2(32,-32),Vector2(-512,-512),1024,Vector2(270,270))
	check(Data.surface_to_world(projected,Vector2(-512,-512),1024,Vector2(270,270)).is_equal_approx(Vector2(32,-32)),"world/surface coordinates round trip")
	data.set_waypoint(Vector2(1,1))
	data.reset(Vector2(600,0))
	check(data.visited_count() == 1 and not data.known(Vector2.ZERO) and data.waypoint == null,"reset discards previous chart and waypoint")
	var store := Store.new(ShelterStore.DIRECTORY,Codec)
	check(store.load_latest().status == "missing","isolated profile")
	change_scene_to_packed(Scene)
	await scene_changed
	var game = current_scene
	var panel = game._map_panel
	if panel == null:
		push_error("Map absent")
		quit(1)
		return
	check(not panel.is_open() and panel._data.visited_count() == 1,"real initial chunk recorded")
	game._community_open = true
	check(not panel.open(),"F4 remains community action")
	game._community_open = false
	game._escort.contact = 2
	check(not panel.open(),"conversation priority")
	game._escort.contact = 0
	game._shelter_pending = {"key":KEY_B}
	check(not panel.open(),"pending simulation command guard")
	game._shelter_pending.clear()
	check(game._inventory_panel.open() and not panel.open(),"inventory modal priority")
	game._inventory_panel.close()
	panel._input(key(KEY_F4))
	check(panel.is_open() and paused and panel._texture != null,"F4 opens actual map")
	var before: Dictionary = game.capture_play_state()
	var position: Vector2 = game.map_position_view().pixel
	check(panel._player == position and panel._floor == game._floor,"real player position and level")
	for i in range(5):
		await physics_frame
	check(not before.is_empty() and game.capture_play_state() == before,"paused map cannot advance world")
	check(not game._pause_menu.open() and not game._inventory_panel.open(),"cannot stack other modal overlays")
	var screen := Data.world_to_surface(position,panel._origin,panel._span(),panel._surface.size)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen
	panel._map_input(click)
	check(panel._data.waypoint != null and Vector2(panel._data.waypoint).is_equal_approx(position),"map click places exact explored marker")
	panel._zoom(-1)
	check(panel._zoom_info.text == "2×","zoom changes scale")
	for i in range(20):
		panel._pan(Vector2(1,1))
	check(panel._origin == Vector2.ZERO,"pan stops at world edge for 2x")
	panel._center_player()
	check(Data.world_to_surface(position,panel._origin,panel._span(),panel._surface.size).distance_to(panel._surface.size/2) < 1.0,"center on player")
	panel._input(key(KEY_ESCAPE))
	check(not paused and not panel.is_open(),"Escape closes and releases map pause")
	check(panel.open() and panel._data.waypoint != null,"marker survives reopening")
	panel._clear_marker()
	check(panel._data.waypoint == null,"remove waypoint button")
	panel.close()
	check(game._bases.create_base(Rect2i(0,0,4,4)) != 0, "create real player base")
	check(panel.open() and panel._base == Vector2(64,64) and panel._data.known(panel._base), "claimed base marker uses authoritative bounds")
	panel.close()
	# Simulate observed another real chunk without modifying simulation state, then
	# ensure successful restore does not carry map discoveries into a different save.
	panel.track(Vector2(600,600))
	panel._data.set_waypoint(Vector2(610,610))
	check(game.restore_play_state(before),"existing checkpoint restore")
	check(panel._data.visited_count() == 1 and panel._data.waypoint == null,"load resets session cartography")
	check(store.load_latest().status == "missing","map never saves or mutates checkpoint store")
	print("OZ_MAP: %d/%d PASS" % [passed,passed+failed])
	quit(0 if failed == 0 else 1)
