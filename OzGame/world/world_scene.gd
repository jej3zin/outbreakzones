extends Node2D
const Terrain = preload("res://world/terrain.gd")
const WorldClock = preload("res://core/world_clock.gd")
const Player = preload("res://entities/player.tscn")
const Stream = preload("res://world/chunk_stream.gd")
const Structures = preload("res://world/building_stream.gd")
const Daylight = preload("res://world/daylight.gd")
const Climate = preload("res://world/climate.gd")
const Calendar = preload("res://world/calendar.gd")
const WeatherEffects = preload("res://world/weather_effects.gd")
const SaveStore = preload("res://world/save_store.gd")
const WorldProbe = preload("res://performance/world_stream_probe.gd")
const SaveProbe = preload("res://world/native_save_probe.gd")
var _clock = WorldClock.new()
var _last_time: String = ""
var _stream: Node2D
var _structures: Node2D
var _daylight: CanvasModulate
var _weather_effects: Node2D
var _climate: Dictionary = {}
var _climate_slot: int = -1
var _rain_preview: bool = false
var _player: CharacterBody2D
var _status: Label
var _location: Label
var _save_store = SaveStore.new("user://world-dev/v1")
var _save_notice: Label
var _pending_save_action: String = ""
var _floor: int = 0
var _floor_building: Node2D = null

func _ready() -> void:
	if Engine.physics_ticks_per_second != WorldClock.TICKS_PER_SECOND:
		push_error("Unexpected World physics tick rate")
		get_tree().quit(1)
		return
	# Preview begins at 08:00; an explicit DEV argument previews the night.
	var start_tick: int = 99000 if OS.get_cmdline_user_args().has("--oz-world-night") else 36000
	if not _clock.restore({"schema": 1, "day_index": 0, "tick_of_day": start_tick}):
		push_error("Invalid World starting time")
		get_tree().quit(1)
		return
	_daylight = Daylight.new()
	_daylight.name = "Daylight"
	add_child(_daylight)
	_stream = Stream.new()
	_stream.name = "Terrain"
	add_child(_stream)
	_structures = Structures.new()
	_structures.name = "Buildings"
	add_child(_structures)
	var actors := Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	add_child(actors)
	_player = Player.instantiate()
	_player.position = Vector2(16, 16)
	actors.add_child(_player)
	var camera: Camera2D = _player.get_node("FollowCamera")
	camera.limit_left = Terrain.MIN_PIXEL
	camera.limit_top = Terrain.MIN_PIXEL
	camera.limit_right = Terrain.MAX_PIXEL
	camera.limit_bottom = Terrain.MAX_PIXEL
	_add_boundaries()
	_rain_preview = OS.get_cmdline_user_args().has("--oz-world-rain")
	var weather_layer := CanvasLayer.new()
	weather_layer.name = "Weather"
	weather_layer.layer = 1
	add_child(weather_layer)
	_weather_effects = WeatherEffects.new()
	_weather_effects.name = "Effects"
	weather_layer.add_child(_weather_effects)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 2
	add_child(hud)
	_status = Label.new()
	_status.name = "Status"
	_status.position = Vector2(12, 8)
	hud.add_child(_status)
	_location = Label.new()
	_location.name = "Location"
	_location.position = Vector2(12, 294)
	hud.add_child(_location)
	_save_notice = Label.new()
	_save_notice.name = "SaveNotice"
	_save_notice.position = Vector2(12, 334)
	_save_notice.text = "F5 salvar | F9 carregar | E escada"
	hud.add_child(_save_notice)
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	_refresh()
	print("OZ_WORLD_TIME_START ", _clock.time_text())
	print("OZ_WORLD_WEATHER_START ", Climate.weather_name(_weather_effects.current_weather()))
	print(_ready_marker())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--oz-world-save-fixture="):
			set_physics_process(false)
			call_deferred("_run_native_save_fixture", arg.trim_prefix("--oz-world-save-fixture="))
			return
	if OS.get_cmdline_user_args().has("--oz-world-perf"):
		add_child(WorldProbe.new())

func _ready_marker() -> String:
	return "OZ_WORLD_READY"

func _add_boundaries() -> void:
	var low: float = Terrain.MIN_PIXEL
	var high: float = Terrain.MAX_PIXEL
	var span := high - low
	var center := (low + high) / 2.0
	_boundary("North", Vector2(center, low - 8), Vector2(span + 32, 16))
	_boundary("South", Vector2(center, high + 8), Vector2(span + 32, 16))
	_boundary("West", Vector2(low - 8, center), Vector2(16, span + 32))
	_boundary("East", Vector2(high + 8, center), Vector2(16, span + 32))

func _boundary(label: String, center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = label
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 2
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collider.shape = rectangle
	body.add_child(collider)
	add_child(body)

func _physics_process(_delta: float) -> void:
	if not _clock.advance_ticks():
		push_error("World clock overflow")
		get_tree().quit(1)
		return
	if not _pending_save_action.is_empty():
		var action := _pending_save_action
		_pending_save_action = ""
		if action == "stairs":
			if not change_floor():
				_save_notice.text = "Aproxime-se da escada"
		else:
			_handle_save_action(action)
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	_refresh()

func _refresh() -> void:
	var second: int = _clock.second_of_day()
	_daylight.apply_second(second)
	var slot: int = Climate.slot_at(_clock.day_index(), second)
	if slot != _climate_slot:
		_climate = Climate.sample(_clock.day_index(), second, Terrain.SEED)
		_climate_slot = slot
	var weather: int = Climate.Weather.RAIN if _rain_preview else int(_climate["weather"])
	var outside: bool = _structures.interior_id().is_empty()
	_weather_effects.apply_weather(weather, _clock.tick_of_day(), outside)
	var weather_label := Climate.weather_name(weather) + (" [DEV]" if _rain_preview else "")
	var clock_text: String = "OzGame | World DEV\n%s — %s | %s\n%s | %s | %d C exterior" % [Calendar.label_at(_clock.day_index()), _clock.time_text(), Daylight.phase_at(second), Climate.season_name(_climate["season"]), weather_label, _climate["temperature_c"]]
	if clock_text != _last_time:
		_status.text = clock_text
		_last_time = clock_text
	var chunk := Terrain.chunk_at(_player.global_position)
	var place: String = "Exterior" if _structures.interior_id().is_empty() else ("1º andar" if _floor == 1 else "Térreo")
	var text := "Região %d,%d | %d/25 chunks | %s\nWASD mover | Shift correr | Ctrl agachar | Roda zoom" % [chunk.x, chunk.y, _stream.active_count(), place]
	if text != _location.text:
		_location.text = text

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _pending_save_action.is_empty():
		if event.physical_keycode == KEY_F5:
			_pending_save_action = "save"
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_E:
			_pending_save_action = "stairs"
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_F9:
			_pending_save_action = "load"
			get_viewport().set_input_as_handled()

func snapshot_state() -> Dictionary:
	var camera = _player.get_node("FollowCamera")
	var state := {"seed": Terrain.SEED, "clock": _clock.snapshot(), "position": _player.position, "zoom": camera.zoom_level()}
	if _floor == 1:
		state["floor"] = 1
	return state

func restore_state(state: Dictionary) -> bool:
	if not SaveStore.valid_state(state):
		return false
	if not _clock.restore(state["clock"]):
		return false
	_apply_floor(0, null)
	_player.position = state["position"]
	_player.velocity = Vector2.ZERO
	var camera = _player.get_node("FollowCamera")
	camera.set_zoom_level(state["zoom"])
	_climate_slot = -1
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	if state.get("floor", 0) == 1:
		_apply_floor(1, _structures.building_at(Terrain.chunk_at(_player.position)))
	_refresh()
	return true

func floor_level() -> int:
	return _floor

func _apply_floor(level: int, building: Node2D) -> void:
	if is_instance_valid(_floor_building):
		_floor_building.set_floor_level(0)
	_floor_building = building if level == 1 else null
	_floor = level
	_player.collision_mask = 5 if level == 1 else 1
	if is_instance_valid(_floor_building):
		_floor_building.set_floor_level(1)

func change_floor() -> bool:
	var building: Node2D = _structures.building_at(Terrain.chunk_at(_player.position))
	if building == null or not building.at_stairs(_player.position):
		return false
	if _floor == 1 and building != _floor_building:
		return false
	var next := 1 - _floor
	var state := snapshot_state()
	if next == 1:
		state["floor"] = 1
	else:
		state.erase("floor")
	if not SaveStore.valid_state(state):
		return false
	_apply_floor(next, building)
	_player.velocity = Vector2.ZERO
	_save_notice.text = "1º andar" if next == 1 else "Térreo"
	_refresh()
	return true

func _handle_save_action(action: String) -> void:
	if action == "save":
		var result: Dictionary = _save_store.save(snapshot_state())
		_save_notice.text = "Salvo: geração %d" % result["generation"] if result["status"] == "ok" else "Save recusado: " + result["status"]
		if result.get("lock_retained", false):
			_save_notice.text += " | Bloqueio retido"
		elif result["status"] == "writer_locked":
			_save_notice.text = "Save bloqueado: outro gravador ou recuperação pendente"
	elif action == "load":
		var result: Dictionary = _save_store.load_latest()
		if result["status"] == "ok" and restore_state(result["state"]):
			_save_notice.text = ("Recuperado: geração " if result["recovered"] else "Carregado: geração ") + str(result["generation"])
		else:
			_save_notice.text = "Carga recusada: " + result["status"]

func _run_native_save_fixture(mode: String) -> void:
	SaveProbe.run(self, mode)
