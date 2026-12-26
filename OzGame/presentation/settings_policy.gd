extends RefCounted
## Device preferences only. Never writes or changes the simulation checkpoint.
const PATH := "user://oz-settings-v1.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS := [30, 60, 120, 0]
const MOVEMENT := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const MODIFIERS := [KEY_SHIFT, KEY_CTRL, KEY_ALT]
const ACTIONS := ["move_up", "move_left", "move_down", "move_right", "move_sprint", "move_crouch"]

static func defaults() -> Dictionary:
	return {"fullscreen": true, "resolution": 0, "fps": 60, "vsync": true,
		"integer_scale": true, "master": 100, "hud": true,
		"bindings": {"move_up": KEY_W, "move_left": KEY_A, "move_down": KEY_S,
			"move_right": KEY_D, "move_sprint": KEY_SHIFT, "move_crouch": KEY_CTRL}}

static func valid(config: Dictionary) -> bool:
	var baseline := defaults()
	if config.size() != baseline.size():
		return false
	for key in baseline:
		if not config.has(key) or typeof(config[key]) != typeof(baseline[key]):
			return false
	if config.resolution < 0 or config.resolution >= RESOLUTIONS.size() or config.fps not in FPS or config.master < 0 or config.master > 100:
		return false
	var used: Array = []
	if config.bindings.size() != ACTIONS.size():
		return false
	for i in ACTIONS.size():
		var key = config.bindings.get(ACTIONS[i])
		if typeof(key) != TYPE_INT or key not in (MOVEMENT if i < 4 else MODIFIERS) or key in used:
			return false
		used.append(key)
	return true

static func read(path: String = PATH) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path) != OK or file.get_value("settings", "version", 0) != 1:
		return defaults()
	var config = file.get_value("settings", "preferences", {})
	return config if config is Dictionary and valid(config) else defaults()

static func write(config: Dictionary, path: String = PATH) -> Error:
	if not valid(config):
		return ERR_INVALID_DATA
	var file := ConfigFile.new()
	file.set_value("settings", "version", 1)
	file.set_value("settings", "preferences", config)
	var temp := path + ".tmp-" + str(OS.get_process_id())
	var result := file.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))
	if result != OK and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	return result

static func hud_enabled(tree: SceneTree) -> bool:
	if not tree.has_meta("oz_settings"):
		tree.set_meta("oz_settings", read())
	return bool(tree.get_meta("oz_settings").hud)

static func current(tree: SceneTree) -> Dictionary:
	if not tree.has_meta("oz_settings"):
		tree.set_meta("oz_settings", read())
	return tree.get_meta("oz_settings").duplicate(true)

static func apply(tree: SceneTree, config: Dictionary, gameplay: bool, display: bool = true, startup: bool = false) -> void:
	if not valid(config):
		return
	tree.set_meta("oz_settings", config.duplicate(true))
	Engine.max_fps = config.fps
	AudioServer.set_bus_mute(0, config.master == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, config.master / 100.0)))
	for action in ACTIONS:
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = config.bindings[action]
		InputMap.action_add_event(action, event)
	var window := tree.root
	if gameplay:
		window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if config.integer_scale else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if display and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if config.vsync else DisplayServer.VSYNC_DISABLED)
		var cli_windowed := startup and ("--windowed" in OS.get_cmdline_args() or "-w" in OS.get_cmdline_args())
		window.mode = Window.MODE_FULLSCREEN if config.fullscreen and not cli_windowed else Window.MODE_WINDOWED
		if window.mode == Window.MODE_WINDOWED:
			var available := DisplayServer.screen_get_usable_rect(window.current_screen)
			var requested: Vector2i = RESOLUTIONS[config.resolution]
			window.size = Vector2i(mini(requested.x, available.size.x), mini(requested.y, available.size.y))
			window.position = available.position + (available.size - window.size) / 2
	if gameplay and is_instance_valid(tree.current_scene) and tree.current_scene.has_method("refresh_interface_settings"):
		tree.current_scene.refresh_interface_settings()
