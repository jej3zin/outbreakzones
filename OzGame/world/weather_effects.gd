extends Node2D
## Bounded screen-space presentation, below HUD, never affects physics.
const Climate = preload("res://world/climate.gd")
const RAIN_LINES: int = 48
var _weather: int = Climate.Weather.CLEAR
var _outside: bool = true
var _animation_step: int = -1

func apply_weather(weather: int, tick: int, outside: bool) -> void:
	@warning_ignore("integer_division")
	var step: int = tick / 2
	var changed := weather != _weather or outside != _outside
	var animate := weather == Climate.Weather.RAIN and outside and step != _animation_step
	_weather = weather
	_outside = outside
	_animation_step = step
	if changed or animate:
		queue_redraw()

func is_outside() -> bool:
	return _outside

func current_weather() -> int:
	return _weather

func animation_step() -> int:
	return _animation_step

func _draw() -> void:
	if not _outside:
		return
	var size := get_viewport_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var bounds := Rect2(Vector2.ZERO, size)
	match _weather:
		Climate.Weather.CLOUDY:
			draw_rect(bounds, Color(0.30, 0.36, 0.43, 0.14))
		Climate.Weather.FOG:
			draw_rect(bounds, Color(0.68, 0.73, 0.76, 0.28))
		Climate.Weather.RAIN:
			draw_rect(bounds, Color(0.26, 0.34, 0.45, 0.18))
			for i in range(RAIN_LINES):
				var x := fposmod(float(i * 137 + _animation_step * 3), size.x + 24.0) - 12.0
				var y := fposmod(float(i * 83 + _animation_step * 11), size.y + 32.0) - 16.0
				draw_line(Vector2(x,y), Vector2(x + 3.0,y + 11.0), Color(0.65,0.77,0.89,0.47), 1.0)
