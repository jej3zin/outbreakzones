extends Node2D
const Terrain = preload("res://world/terrain.gd")
const WorldClock = preload("res://core/world_clock.gd")
const Player = preload("res://entities/player.tscn")
const Stream = preload("res://world/chunk_stream.gd")
const Structures = preload("res://world/building_stream.gd")
const Daylight = preload("res://world/daylight.gd")
var _clock = WorldClock.new()
var _last_time: String = ""
var _stream: Node2D
var _structures: Node2D
var _daylight: CanvasModulate
var _player: CharacterBody2D
var _status: Label
var _location: Label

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
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	_status = Label.new()
	_status.position = Vector2(12, 8)
	hud.add_child(_status)
	_location = Label.new()
	_location.position = Vector2(12, 310)
	hud.add_child(_location)
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	_refresh()
	print("OZ_WORLD_TIME_START ", _clock.time_text())
	print("OZ_WORLD_READY")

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
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	_refresh()

func _refresh() -> void:
	var second: int = _clock.second_of_day()
	_daylight.apply_second(second)
	var clock_text: String = "OzGame | World DEV\nDia %d — %s | %s" % [_clock.day_index() + 1, _clock.time_text(), Daylight.phase_at(second)]
	if clock_text != _last_time:
		_status.text = clock_text
		_last_time = clock_text
	var chunk := Terrain.chunk_at(_player.global_position)
	var place: String = "Exterior" if _structures.interior_id().is_empty() else "Interior"
	var text := "Região %d,%d | %d/25 chunks | %s\nWASD mover | Shift correr | Ctrl agachar | Roda zoom" % [chunk.x, chunk.y, _stream.active_count(), place]
	if text != _location.text:
		_location.text = text
