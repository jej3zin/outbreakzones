extends RefCounted
## DEV needs in integer units; one clock is the time authority.
## Hunger/thirst: 0 satisfied, LIMIT critical. Energy/stamina: LIMIT full, 0 depleted.
const Foods = preload("res://survival/food_catalog.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Injuries = preload("res://survival/injuries.gd")
enum Activity { REST, WALK, SPRINT }
const LIMIT: int = Clock.TICKS_PER_DAY
const MAX_BATCH: int = Clock.TICKS_PER_DAY
const FOOD_RELIEF: int = 27000
const WATER_RELIEF: int = 36000
const SPRINT_MIN: int = 10800
const SLEEP_ENERGY_RATE: int = 4
const SLEEP_STAMINA_RATE: int = 20
var _clock: RefCounted
var _actors: RefCounted
var _owner: int = 0
var _cursor: int = 0
var _hunger: int = 0
var _thirst: int = 0
var _energy: int = LIMIT
var _stamina: int = LIMIT

func _absolute_tick() -> int:
	return _clock.day_index() * Clock.TICKS_PER_DAY + _clock.tick_of_day()

func _alive() -> bool:
	if _actors == null or _actors.player_id() != _owner:
		return false
	var actor: Dictionary = _actors.actor_view(_owner)
	return not actor.is_empty() and actor["state"] == Registry.State.ROUTINE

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
	_cursor = _absolute_tick()
	return true

func sync(activity: Variant) -> bool:
	# Caller supplies activity actually performed over elapsed active ticks.
	# Integration calls this at each simulation step, not per rendered frame.
	if not _alive() or typeof(activity) != TYPE_INT or activity < Activity.REST or activity > Activity.SPRINT:
		return false
	var now: int = _absolute_tick()
	var ticks: int = now - _cursor
	if ticks < 0 or ticks > MAX_BATCH or (_clock.is_paused() and ticks != 0):
		return false
	if ticks == 0:
		return true
	var hunger_rate: int = 1 + int(activity)
	var thirst_rate: int = 2 + int(activity)
	var energy_rate: int = 1 + int(activity)
	var stamina_rate: int = 20
	if activity == Activity.WALK:
		stamina_rate = 4
	elif activity == Activity.SPRINT:
		stamina_rate = -30
	_hunger = mini(LIMIT, _hunger + ticks * hunger_rate)
	_thirst = mini(LIMIT, _thirst + ticks * thirst_rate)
	_energy = maxi(0, _energy - ticks * energy_rate)
	_stamina = clampi(_stamina + ticks * stamina_rate, 0, LIMIT)
	_cursor = now
	return true

# Trusted simulation activity, not a player command or time skip.
# Caller synchronizes injuries as resting first, and wakes before a threat/hit.
func can_sleep(injuries: RefCounted) -> bool:
	return _alive() and not _clock.is_paused() and _cursor == _absolute_tick() and injuries is Injuries and injuries.safe_for_sleep(_clock, _actors, _cursor)

func sync_sleep(injuries: RefCounted) -> bool:
	# No independent sleep meter or clock. Only elapsed active ticks earn recovery.
	if not _alive() or _clock.is_paused() or not injuries is Injuries or not injuries.safe_for_sleep(_clock, _actors, _cursor):
		return false
	var now: int = _absolute_tick()
	var ticks: int = now - _cursor
	if ticks < 0 or ticks > MAX_BATCH:
		return false
	if ticks == 0:
		return true
	_hunger = mini(LIMIT, _hunger + ticks)
	_thirst = mini(LIMIT, _thirst + ticks * 2)
	_energy = mini(LIMIT, _energy + ticks * SLEEP_ENERGY_RATE)
	_stamina = mini(LIMIT, _stamina + ticks * SLEEP_STAMINA_RATE)
	_cursor = now
	return true

func can_sprint() -> bool:
	return _alive() and not _clock.is_paused() and _cursor == _absolute_tick() and _energy > 0 and _stamina >= SPRINT_MIN

func consume(actor_id: int, supplies: RefCounted, item_id: String) -> bool:
	# No state changes until the real pack debit succeeds. Single-threaded domain.
	if not _alive() or actor_id != _owner or _clock.is_paused() or _cursor != _absolute_tick():
		return false
	if not supplies is Containers or not supplies.owns_registry(_actors):
		return false
	if Foods.RELIEF.has(item_id):
		if _hunger == 0 or not supplies.consume_supply(actor_id, item_id):
			return false
		_hunger = maxi(0, _hunger - Foods.RELIEF[item_id])
		return true
	if item_id == "water":
		if _thirst == 0 or not supplies.consume_supply(actor_id, item_id):
			return false
		_thirst = maxi(0, _thirst - WATER_RELIEF)
		return true
	return false

func snapshot() -> Dictionary:
	if _clock == null:
		return {}
	return {"schema": 1, "owner": _owner, "tick": _cursor, "hunger": _hunger,
		"thirst": _thirst, "energy": _energy, "stamina": _stamina}

func restore(data: Dictionary) -> bool:
	# Restore a matching clock/actor session, never independently rewind time.
	if not _alive() or data.size() != 7:
		return false
	for key in ["schema","owner","tick","hunger","thirst","energy","stamina"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != 1 or data["owner"] != _owner or data["tick"] != _absolute_tick():
		return false
	for key in ["hunger","thirst","energy","stamina"]:
		if data[key] < 0 or data[key] > LIMIT:
			return false
	_cursor = data["tick"]
	_hunger = data["hunger"]
	_thirst = data["thirst"]
	_energy = data["energy"]
	_stamina = data["stamina"]
	return true

# Scalar projection for the hot-path session alignment check.
func synchronized_at(tick: int) -> bool:
	return _clock != null and _cursor == tick
