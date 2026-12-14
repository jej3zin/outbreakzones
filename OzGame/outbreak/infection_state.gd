extends RefCounted
## Fictional game-state machine. No real disease model, wall clock or scene dependency.
## Configuration is explicit, synthetic and immutable for this instance.
const Clock = preload("res://core/world_clock.gd")
enum Stage { HEALTHY, EXPOSED, INFECTED, SYMPTOMATIC, CRITICAL, TRANSFORMED }
const MAX_BATCH: int = Clock.MAX_BATCH
const RNG_MODULUS: int = 2147483647
const CHANCE_SCALE: int = 10000

var _configured: bool = false
var _durations: Array[int] = []
var _chance: int = 0
var _stage: int = Stage.HEALTHY
var _remaining: int = 0
var _rng_state: int = 1

func configure(durations: Array, chance: Variant, seed: Variant) -> bool:
	if _configured or durations.size() != 4 or typeof(chance) != TYPE_INT or typeof(seed) != TYPE_INT:
		return false
	if chance < 0 or chance > CHANCE_SCALE or seed <= 0 or seed >= RNG_MODULUS:
		return false
	for duration in durations:
		if typeof(duration) != TYPE_INT or duration <= 0 or duration > MAX_BATCH:
			return false
	for duration in durations:
		_durations.append(int(duration))
	_chance = int(chance)
	_rng_state = int(seed)
	_configured = true
	return true

func stage() -> int:
	return _stage

func ticks_remaining() -> int:
	return _remaining

func expose() -> bool:
	if not _configured or _stage != Stage.HEALTHY:
		return false
	_stage = Stage.EXPOSED
	_remaining = _durations[0]
	return true

func advance_ticks(ticks: Variant = 1) -> bool:
	if not _configured or typeof(ticks) != TYPE_INT or ticks < 0 or ticks > MAX_BATCH:
		return false
	var budget: int = int(ticks)
	# At most four transitions; terminal/healthy states consume no RNG or work.
	while budget > 0 and _stage > Stage.HEALTHY and _stage < Stage.TRANSFORMED:
		if budget < _remaining:
			_remaining -= budget
			break
		budget -= _remaining
		if _stage == Stage.EXPOSED:
			# Isolated deterministic game RNG. No global RNG or unbounded rejection loop.
			_rng_state = (_rng_state * 48271) % RNG_MODULUS
			if (_rng_state - 1) * CHANCE_SCALE >= _chance * (RNG_MODULUS - 1):
				_stage = Stage.HEALTHY
				_remaining = 0
				break
		_stage += 1
		_remaining = 0 if _stage == Stage.TRANSFORMED else _durations[_stage - 1]
	return true

func snapshot() -> Dictionary:
	if not _configured:
		return {}
	return {"schema": 1, "durations": _durations.duplicate(), "chance": _chance,
		"stage": _stage, "remaining": _remaining, "rng_state": _rng_state}

func restore(data: Dictionary) -> bool:
	# Policy must match; caller chooses a migration rather than silently rebalancing saves.
	if not _configured or data.size() != 6:
		return false
	for key in ["schema", "chance", "stage", "remaining", "rng_state"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	var durations: Variant = data.get("durations")
	if typeof(durations) != TYPE_ARRAY or durations.size() != 4:
		return false
	for i in range(4):
		if typeof(durations[i]) != TYPE_INT or durations[i] != _durations[i]:
			return false
	if data["schema"] != 1 or data["chance"] != _chance:
		return false
	var next_stage: int = data["stage"]
	var next_remaining: int = data["remaining"]
	var next_rng: int = data["rng_state"]
	if next_stage < Stage.HEALTHY or next_stage > Stage.TRANSFORMED or next_rng <= 0 or next_rng >= RNG_MODULUS:
		return false
	if next_stage == Stage.HEALTHY or next_stage == Stage.TRANSFORMED:
		if next_remaining != 0:
			return false
	elif next_remaining <= 0 or next_remaining > _durations[next_stage - 1]:
		return false
	_stage = next_stage
	_remaining = next_remaining
	_rng_state = next_rng
	return true
