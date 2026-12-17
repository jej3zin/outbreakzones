extends RefCounted
## DEV gameplay model; not physiological or clinical simulation.
## Trusted simulation supplies actual environment for each elapsed interval.
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const LIMIT: int = Clock.TICKS_PER_DAY
const MAX_BATCH: int = Clock.TICKS_PER_DAY
const AMBIENT_MIN: int = -500
const AMBIENT_MAX: int = 600
const NEUTRAL: int = 37000
const BODY_MIN: int = 31000
const BODY_MAX: int = 43000
const COLD: int = 35000
const HOT: int = 39000
const SANITY_LOW: int = 27000
const SANITY_CRITICAL: int = 10800
enum Thermal { COLD, COMFORTABLE, HOT }
var _clock: RefCounted
var _actors: RefCounted
var _owner: int = 0
var _cursor: int = 0
var _body: int = NEUTRAL
var _sanity: int = LIMIT
var _restore_open: bool = true

func _now() -> int:
	return _clock.day_index() * Clock.TICKS_PER_DAY + _clock.tick_of_day()

func _alive() -> bool:
	if _actors == null or _actors.player_id() != _owner:
		return false
	var actor: Dictionary = _actors.actor_view(_owner)
	return not actor.is_empty() and actor["state"] == Registry.State.ROUTINE

func _current() -> bool:
	return _alive() and not _clock.is_paused() and _cursor == _now()

func configure(clock: RefCounted, actors: RefCounted) -> bool:
	if _clock != null or not clock is Clock or not actors is Registry:
		return false
	var owner: int = actors.player_id()
	var actor: Dictionary = actors.actor_view(owner)
	if owner <= 0 or actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	_clock = clock
	_actors = actors
	_owner = owner
	_cursor = _now()
	return true

static func thermal_target(ambient: int, sheltered: bool, wet: bool) -> int:
	# Ambient in tenths of a degree; displayed body temperature in thousandths.
	# Abstract DEV insulation: shelter halves ambient deviation, dampness cools.
	var offset: int = (ambient - 200) * 15
	if sheltered:
		@warning_ignore("integer_division")
		offset = offset / 2
	if wet:
		offset -= 1500
	return clampi(NEUTRAL + offset, BODY_MIN, BODY_MAX)

func sync(ambient: Variant, sheltered: Variant, wet: Variant, threatened: Variant) -> bool:
	if not _alive() or typeof(ambient) != TYPE_INT or ambient < AMBIENT_MIN or ambient > AMBIENT_MAX:
		return false
	if typeof(sheltered) != TYPE_BOOL or typeof(wet) != TYPE_BOOL or typeof(threatened) != TYPE_BOOL:
		return false
	var now: int = _now()
	var ticks: int = now - _cursor
	if ticks < 0 or ticks > MAX_BATCH or (_clock.is_paused() and ticks != 0):
		return false
	if ticks == 0:
		return true
	var target: int = thermal_target(ambient, sheltered, wet)
	# Exact integer convergence, never overshoots; split batches are equivalent.
	_body += clampi(target - _body, -ticks, ticks)
	# Stress depends on exposure for this interval, not the final body temperature.
	# This keeps a constant-input batch equivalent to individual simulation ticks.
	var rate: int = 0
	if threatened:
		rate -= 8
	if target <= COLD or target >= HOT:
		rate -= 2
	if wet:
		rate -= 1
	if rate == 0 and sheltered:
		rate = 3
	_sanity = clampi(_sanity + rate * ticks, 0, LIMIT)
	_cursor = now
	_restore_open = false
	return true

func thermal_state() -> int:
	if _body <= COLD:
		return Thermal.COLD
	if _body >= HOT:
		return Thermal.HOT
	return Thermal.COMFORTABLE

func is_distressed() -> bool:
	return _sanity <= SANITY_LOW

func can_sprint() -> bool:
	# Additional gate for runtime: does not itself change speed or other meters.
	return _current() and thermal_state() == Thermal.COMFORTABLE and _sanity > SANITY_CRITICAL

func snapshot() -> Dictionary:
	if _clock == null:
		return {}
	return {"schema":1,"owner":_owner,"tick":_cursor,"body":_body,"sanity":_sanity}

func restore(data: Dictionary) -> bool:
	# Trusted loader; validate all fields before mutation, one fresh restore.
	if not _restore_open or not _alive() or data.size() != 5:
		return false
	for key in ["schema","owner","tick","body","sanity"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != 1 or data["owner"] != _owner or data["tick"] != _now():
		return false
	if data["body"] < BODY_MIN or data["body"] > BODY_MAX or data["sanity"] < 0 or data["sanity"] > LIMIT:
		return false
	_cursor = data["tick"]
	_body = data["body"]
	_sanity = data["sanity"]
	_restore_open = false
	return true

func synchronized_at(tick: int) -> bool:
	return _clock != null and _cursor == tick
