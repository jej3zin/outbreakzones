extends Camera2D
## Discrete zoom preserves integer sampling in the provisional pixel viewport.
const MIN_LEVEL: int = 1
const MAX_LEVEL: int = 3
var _level: int = 1

func _ready() -> void:
	set_zoom_level(_level)

func zoom_level() -> int:
	return _level

func set_zoom_level(level: int) -> void:
	_level = clampi(level, MIN_LEVEL, MAX_LEVEL)
	zoom = Vector2.ONE * float(_level)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_level(_level + 1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_level(_level - 1)
			get_viewport().set_input_as_handled()
