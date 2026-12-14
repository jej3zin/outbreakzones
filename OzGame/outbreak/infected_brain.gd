extends RefCounted
## Intent-only fictional infected FSM; does not move actors or apply damage.
const Perception = preload("res://outbreak/infected_perception.gd")
const Clock = preload("res://core/world_clock.gd")
enum State { DORMANT, PATROL, INVESTIGATE, CHASE, ATTACK, LOST }
var _configured: bool = false
var _vision: int = 0
var _hearing: int = 0
var _attack: int = 0
var _memory: int = 0
var _state: int = State.DORMANT
var _has_target: bool = false
var _target := Vector2i.ZERO
var _floor: int = 0
var _remaining: int = 0

func configure(vision: Variant, hearing: Variant, attack: Variant, memory: Variant) -> bool:
	if _configured:
		return false
	for value in [vision, hearing, attack, memory]:
		if typeof(value) != TYPE_INT or value <= 0:
			return false
	if vision > Perception.MAX_RANGE or hearing > Perception.MAX_RANGE or attack > vision or memory > Clock.MAX_BATCH:
		return false
	_vision = int(vision)
	_hearing = int(hearing)
	_attack = int(attack)
	_memory = int(memory)
	_configured = true
	return true

func wake() -> bool:
	if not _configured or _state != State.DORMANT:
		return false
	_state = State.PATROL
	return true

func observe(origin: Vector2i, origin_floor: int, target: Vector2i, target_floor: int, visual_cue: bool, sound_cue: bool) -> bool:
	if not _configured or not Perception.valid_position(origin, origin_floor) or not Perception.valid_position(target, target_floor):
		return false
	var seen: bool = visual_cue and Perception.can_sense(origin, origin_floor, target, target_floor, _vision)
	var heard: bool = sound_cue and Perception.can_sense(origin, origin_floor, target, target_floor, _hearing)
	if not seen and not heard:
		return lose_contact()
	_target = target
	_floor = target_floor
	_has_target = true
	_remaining = _memory
	if seen:
		_state = State.ATTACK if (target - origin).length_squared() <= _attack * _attack else State.CHASE
	else:
		_state = State.INVESTIGATE
	return true

func lose_contact() -> bool:
	if not _configured:
		return false
	if _state == State.INVESTIGATE or _state == State.CHASE or _state == State.ATTACK:
		_state = State.LOST
	# Repeated misses do not refresh memory or replace the last sensed position.
	return true

func advance_ticks(ticks: Variant = 1) -> bool:
	if not _configured or typeof(ticks) != TYPE_INT or ticks < 0 or ticks > Clock.MAX_BATCH:
		return false
	if _state == State.LOST:
		_remaining = maxi(0, _remaining - int(ticks))
		if _remaining == 0:
			_state = State.PATROL
			_has_target = false
			_target = Vector2i.ZERO
			_floor = 0
	return true

func intent() -> Dictionary:
	if not _configured:
		return {}
	return {"state": _state, "has_target": _has_target, "target": _target,
		"floor": _floor, "memory_remaining": _remaining}

func restore_intent(data: Dictionary) -> bool:
	if not _configured or data.size() != 5:
		return false
	for key in ["state", "floor", "memory_remaining"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if typeof(data.get("has_target")) != TYPE_BOOL or typeof(data.get("target")) != TYPE_VECTOR2I:
		return false
	var state: int = data["state"]
	var remaining: int = data["memory_remaining"]
	if state < State.DORMANT or state > State.LOST:
		return false
	if state == State.DORMANT or state == State.PATROL:
		if data["has_target"] or data["target"] != Vector2i.ZERO or data["floor"] != 0 or remaining != 0:
			return false
	else:
		if not data["has_target"] or remaining <= 0 or remaining > _memory or not Perception.valid_position(data["target"], data["floor"]):
			return false
		if state != State.LOST and remaining != _memory:
			return false
	_state = state
	_has_target = data["has_target"]
	_target = data["target"]
	_floor = data["floor"]
	_remaining = remaining
	return true
