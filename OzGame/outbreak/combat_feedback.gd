extends Node2D
## Ephemeral visual response, never writes simulation state or checkpoints.
var _remaining: float = 0.0
var _result: Dictionary = {}
var _reach: int = 0
var _player_sprite: Sprite2D
var _sprite_rest := Vector2.ZERO
var _pose_direction := Vector2.ZERO

func _ready() -> void:
	z_index = 10
	set_process(false)

func show_attempt(result: Dictionary, reach: int) -> void:
	_result = result.duplicate(true)
	_reach = reach
	position = Vector2(result["origin"])
	_remaining = 0.45
	set_process(true)
	queue_redraw()

func clear_feedback() -> void:
	_reset_player_pose()
	_remaining = 0.0
	_result.clear()
	set_process(false)
	queue_redraw()

func active() -> bool:
	return _remaining > 0.0

func _process(delta: float) -> void:
	_remaining -= delta
	if is_instance_valid(_player_sprite):
		var fraction := clampf((0.45-_remaining)/0.22,0.0,1.0)
		_player_sprite.position = _sprite_rest + _pose_direction * 5.0 * sin(PI*fraction)
	if _remaining <= 0.0:
		clear_feedback()

func _draw() -> void:
	if _remaining <= 0.0 or _result.is_empty():
		return
	var hit: bool = _result["status"] == "hit"
	var color := Color("#ffe4a3") if hit else Color("#c6c6c6")
	var delta := Vector2(_result["target"])-Vector2(_result["origin"])
	var angle := delta.angle()
	draw_arc(Vector2.ZERO,float(_reach)+4.0,angle-0.8,angle+0.8,20,color,2.0)
	if hit:
		draw_circle(delta,7.0,Color("#e89961"),false,2.0)
		draw_string(ThemeDB.fallback_font,delta+Vector2(-12,-48),"-%d" % _result["damage"],HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)

func animate_player(sprite: Sprite2D, direction: Vector2) -> void:
	_reset_player_pose()
	_player_sprite = sprite
	_sprite_rest = sprite.position
	_pose_direction = direction.normalized()
	# Immediately show a small lunge even before the next render frame.
	sprite.position = _sprite_rest + _pose_direction*3.0

func _reset_player_pose() -> void:
	if is_instance_valid(_player_sprite):
		_player_sprite.position = _sprite_rest
	_player_sprite = null
	_pose_direction = Vector2.ZERO
