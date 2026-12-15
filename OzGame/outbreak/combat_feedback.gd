extends Node2D
## Ephemeral visual response, never writes simulation state or checkpoints.
var _remaining: float = 0.0
var _result: Dictionary = {}
var _reach: int = 0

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
	_remaining = 0.0
	_result.clear()
	set_process(false)
	queue_redraw()

func active() -> bool:
	return _remaining > 0.0

func _process(delta: float) -> void:
	_remaining -= delta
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
