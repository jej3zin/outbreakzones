extends Node2D
## Ephemeral visual response, never writes simulation state or checkpoints.
const ATTACK_ATLAS = preload("res://assets/outbreak/player_attack_64.svg")
const DURATION: float = 0.45
const WINDUP: float = 0.08
const IMPACT_END: float = 0.23
var _remaining: float = 0.0
var _result: Dictionary = {}
var _reach: int = 0
var _player_sprite: Sprite2D
var _sprite_rest := Vector2.ZERO
var _pose_direction := Vector2.ZERO
var _sprite_texture: Texture2D
var _sprite_hframes: int = 1
var _sprite_vframes: int = 1
var _sprite_frame: int = 0
var _sprite_flip_h: bool = false
var _pose_row: int = 0

func _ready() -> void:
	z_index = 10
	set_process(false)

func show_attempt(result: Dictionary, reach: int) -> void:
	_result = result.duplicate(true)
	_reach = reach
	position = Vector2(result["origin"])
	_remaining = DURATION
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
		var elapsed := DURATION-_remaining
		var phase := 0 if elapsed < WINDUP else (1 if elapsed < IMPACT_END else 2)
		_player_sprite.frame_coords = Vector2i(phase,_pose_row)
		var offset := -2.0 if phase == 0 else (7.0 if phase == 1 else 2.0)
		_player_sprite.position = _sprite_rest + _pose_direction*offset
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
	_sprite_texture = sprite.texture
	_sprite_hframes = sprite.hframes
	_sprite_vframes = sprite.vframes
	_sprite_frame = sprite.frame
	_sprite_flip_h = sprite.flip_h
	_pose_direction = direction.normalized()
	if _pose_direction.is_zero_approx():
		_pose_direction = Vector2.DOWN
	_pose_row = 0 if absf(_pose_direction.x) >= absf(_pose_direction.y) else (1 if _pose_direction.y > 0.0 else 2)
	sprite.texture = ATTACK_ATLAS
	sprite.hframes = 3
	sprite.vframes = 3
	sprite.flip_h = _pose_row == 0 and _pose_direction.x < 0.0
	sprite.frame_coords = Vector2i(0,_pose_row)
	sprite.position = _sprite_rest - _pose_direction*2.0

func _reset_player_pose() -> void:
	if is_instance_valid(_player_sprite):
		_player_sprite.position = _sprite_rest
		_player_sprite.texture = _sprite_texture
		_player_sprite.hframes = _sprite_hframes
		_player_sprite.vframes = _sprite_vframes
		_player_sprite.frame = _sprite_frame
		_player_sprite.flip_h = _sprite_flip_h
	_player_sprite = null
	_sprite_texture = null
	_pose_direction = Vector2.ZERO
