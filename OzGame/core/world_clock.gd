extends RefCounted
## Domain clock. One simulation tick = 1/60 real gameplay second.
## Exactly 108000 active ticks advance one in-world day.
const TICKS_PER_SECOND: int = 60
const REAL_SECONDS_PER_DAY: int = 1800
const TICKS_PER_DAY: int = TICKS_PER_SECOND * REAL_SECONDS_PER_DAY
const GAME_SECONDS_PER_DAY: int = 86400
const MAX_DAY_INDEX: int = 3650000
const MAX_BATCH: int = TICKS_PER_DAY * 365
var _day_index: int = 0
var _tick_of_day: int = 0
var _paused: bool = false

func advance_ticks(ticks: int = 1) -> bool:
	if ticks < 0 or ticks > MAX_BATCH:
		return false
	if _paused:
		return true
	var total: int = _tick_of_day + ticks
	@warning_ignore("integer_division")
	var elapsed_days: int = total / TICKS_PER_DAY
	if elapsed_days > MAX_DAY_INDEX - _day_index:
		return false
	_day_index += elapsed_days
	_tick_of_day = total % TICKS_PER_DAY
	return true

func set_paused(value: bool) -> void:
	_paused = value

func is_paused() -> bool:
	return _paused

func day_index() -> int:
	return _day_index

func tick_of_day() -> int:
	return _tick_of_day

func second_of_day() -> int:
	@warning_ignore("integer_division")
	var second: int = _tick_of_day * GAME_SECONDS_PER_DAY / TICKS_PER_DAY
	return second

func time_text() -> String:
	var seconds: int = second_of_day()
	@warning_ignore("integer_division")
	var hours: int = seconds / 3600
	@warning_ignore("integer_division")
	var minutes: int = (seconds % 3600) / 60
	return "%02d:%02d" % [hours, minutes]

func snapshot() -> Dictionary:
	return {"schema": 1, "day_index": _day_index, "tick_of_day": _tick_of_day}

func restore(data: Dictionary) -> bool:
	if data.get("schema") != 1:
		return false
	var day: Variant = data.get("day_index")
	var tick: Variant = data.get("tick_of_day")
	if typeof(day) != TYPE_INT or typeof(tick) != TYPE_INT:
		return false
	if day < 0 or day > MAX_DAY_INDEX or tick < 0 or tick >= TICKS_PER_DAY:
		return false
	_day_index = day
	_tick_of_day = tick
	return true
