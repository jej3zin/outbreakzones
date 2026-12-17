extends RefCounted
## Isolated DEV injury domain. Registry owns HP; clock owns time.
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
enum Severity { NONE, LIGHT, MODERATE, SEVERE }
const UNIT: int = 600
const MAX_BURDEN: int = Registry.MAX_HEALTH * UNIT
const MAX_BATCH: int = Clock.TICKS_PER_DAY
var _clock: RefCounted
var _actors: RefCounted
var _supplies: RefCounted
var _owner: int = 0
var _cursor: int = 0
var _observed_hp: int = 0
var _burden: int = 0
var _bleeding: int = 0
var _remainder: int = 0
var _restore_open: bool = true
# Earliest tick from which uninterrupted non-bleeding sleep may be credited.
var _sleep_safe_since: int = 0

func _now() -> int:
	return _clock.day_index() * Clock.TICKS_PER_DAY + _clock.tick_of_day()

func _player() -> Dictionary:
	if _actors == null or _actors.player_id() != _owner:
		return {}
	return _actors.actor_view(_owner)

func _alive() -> bool:
	var actor: Dictionary = _player()
	return not actor.is_empty() and actor["state"] == Registry.State.ROUTINE

func _current() -> bool:
	return _alive() and not _clock.is_paused() and _cursor == _now()

func configure(clock: RefCounted, actors: RefCounted, supplies: RefCounted) -> bool:
	if _clock != null or not clock is Clock or not actors is Registry or not supplies is Containers:
		return false
	var owner: int = actors.player_id()
	var actor: Dictionary = actors.actor_view(owner)
	if owner <= 0 or actor.is_empty() or actor["state"] != Registry.State.ROUTINE or not supplies.owns_registry(actors):
		return false
	_clock = clock
	_actors = actors
	_supplies = supplies
	_owner = owner
	_cursor = _now()
	_sleep_safe_since = _cursor
	_observed_hp = actor["health"]
	return true

static func _severity_for(burden: int) -> int:
	if burden >= 25 * UNIT:
		return Severity.SEVERE
	if burden >= 10 * UNIT:
		return Severity.MODERATE
	return Severity.LIGHT if burden > 0 else Severity.NONE

func severity() -> int:
	return _severity_for(_burden)

func observe_hit() -> bool:
	# Trusted simulation calls after confirmed registry damage at current tick.
	# No caller-supplied HP/damage, no second immediate HP debit.
	if not _current():
		return false
	var hp: int = _player()["health"]
	var damage: int = _observed_hp - hp
	if damage <= 0:
		return false
	_observed_hp = hp
	_burden = mini(MAX_BURDEN, _burden + damage * UNIT)
	_bleeding = maxi(_bleeding, severity())
	_restore_open = false
	return true

func bandage(actor_id: int) -> bool:
	if not _current() or actor_id != _owner or _bleeding == 0 or _player()["health"] != _observed_hp:
		return false
	if not _supplies.consume_supply(actor_id, "bandage"):
		return false
	_bleeding = 0
	_remainder = 0
	_sleep_safe_since = _cursor
	_restore_open = false
	return true

func sync(resting: Variant) -> bool:
	# One bounded update; call before combat commands, once per simulation step.
	if not _alive() or typeof(resting) != TYPE_BOOL or _player()["health"] != _observed_hp:
		return false
	var ticks: int = _now() - _cursor
	if ticks < 0 or ticks > MAX_BATCH or (_clock.is_paused() and ticks != 0):
		return false
	if ticks == 0:
		return true
	if _bleeding > 0:
		var units: int = _remainder + ticks * _bleeding
		@warning_ignore("integer_division")
		var damage: int = mini(_observed_hp, units / UNIT)
		if damage > 0 and not _actors.apply_survival_damage(_owner, damage):
			return false
		if damage == _observed_hp:
			# Stop at the first lethal tick, even when called with a large batch.
			@warning_ignore("integer_division")
			var lethal_ticks: int = (damage * UNIT - _remainder + _bleeding - 1) / _bleeding
			_cursor += lethal_ticks
			_observed_hp = 0
			_remainder = 0
			_restore_open = false
			return true
		_observed_hp -= damage
		_remainder = units % UNIT
	elif resting:
		_burden = maxi(0, _burden - ticks)
	_cursor += ticks
	_restore_open = false
	return true

func can_sprint() -> bool:
	# Additional gate to combine with S03 needs.can_sprint in the integration.
	return _current() and _player()["health"] == _observed_hp and severity() < Severity.SEVERE

func snapshot() -> Dictionary:
	if _clock == null:
		return {}
	return {"schema": 1, "owner": _owner, "tick": _cursor, "observed_hp": _observed_hp,
		"burden": _burden, "bleeding": _bleeding, "remainder": _remainder}

func restore(data: Dictionary) -> bool:
	# Trusted checkpoint loader, fresh matching live registry/clock/pack only.
	if not _restore_open or not _alive() or data.size() != 7:
		return false
	for key in ["schema","owner","tick","observed_hp","burden","bleeding","remainder"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != 1 or data["owner"] != _owner or data["tick"] != _now() or data["observed_hp"] != _player()["health"]:
		return false
	if data["burden"] < 0 or data["burden"] > MAX_BURDEN or data["bleeding"] < 0 or data["bleeding"] > Severity.SEVERE:
		return false
	if data["remainder"] < 0 or data["remainder"] >= UNIT:
		return false
	if data["bleeding"] == 0 and data["remainder"] != 0:
		return false
	if data["bleeding"] != 0 and data["bleeding"] != _severity_for(data["burden"]):
		return false
	_cursor = data["tick"]
	_sleep_safe_since = _cursor
	_observed_hp = data["observed_hp"]
	_burden = data["burden"]
	_bleeding = data["bleeding"]
	_remainder = data["remainder"]
	_restore_open = false
	return true

# Read-only, same-session gate for S05. No permission to advance either domain.
func safe_for_sleep(clock: RefCounted, actors: RefCounted, since_tick: int) -> bool:
	return _clock == clock and _actors == actors and _current() and _bleeding == 0 and since_tick >= _sleep_safe_since and since_tick <= _cursor and _player()["health"] == _observed_hp

# No dictionary allocation or second HP authority.
func synchronized_at(tick: int, health: int) -> bool:
	return _clock != null and _cursor == tick and _observed_hp == health
