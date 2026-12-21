extends RefCounted
## C02c R5b: sparse injury records. HP remains exclusively in Registry.
## Same burden, severity, bleeding rate and bandage effect as player injuries.
const Injuries = preload("res://survival/injuries.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Clock = preload("res://core/world_clock.gd")
var _actors: WeakRef
var _clock: RefCounted
var _cursor: int = -1
var _rows: Dictionary = {}
var _used: bool = false

func _now() -> int:
	return _clock.day_index()*Clock.TICKS_PER_DAY+_clock.tick_of_day()

func configure(clock: RefCounted,actors: RefCounted) -> bool:
	if _clock != null or not clock is Clock or not actors is Registry or actors.player_id() <= 0:
		return false
	_clock = clock
	_actors = weakref(actors)
	_cursor = _now()
	actors.npc_wounded.connect(_observe_hit)
	return true

func _live(id: int) -> bool:
	var actors = _actors.get_ref() if _actors != null else null
	if actors == null or id == actors.player_id():
		return false
	return actors.actor_view(id).get("state",-1) in [Registry.State.ROUTINE,Registry.State.FLEE]

# Called synchronously by the HP authority after a confirmed surviving hit.
func _observe_hit(id: int,damage: int) -> void:
	if not _live(id) or damage <= 0 or damage > Registry.MAX_HEALTH:
		return
	var row: Dictionary = _rows.get(id,{"burden":0,"bleeding":0,"remainder":0})
	row["burden"] = mini(Injuries.MAX_BURDEN,row["burden"]+damage*Injuries.UNIT)
	row["bleeding"] = Injuries._severity_for(row["burden"])
	_rows[id] = row
	_used = true

func used() -> bool:
	return _used

func view(id: int) -> Dictionary:
	if not _rows.has(id) or not _live(id):
		return {}
	var row: Dictionary = _rows[id].duplicate()
	row["severity"] = Injuries._severity_for(row["burden"])
	return row

func bleeding(id: int) -> int:
	return int(_rows[id]["bleeding"]) if _rows.has(id) and _live(id) else 0

# One bounded world settlement. Existing offscreen wounds age without
# simulating offscreen navigation or treatment. No new injuries are fabricated.
func advance() -> bool:
	if _clock == null or _actors.get_ref() == null:
		return false
	var elapsed := _now()-_cursor
	if elapsed < 0 or elapsed > Clock.MAX_BATCH or (_clock.is_paused() and elapsed != 0):
		return false
	if elapsed == 0:
		return true
	var actors: RefCounted = _actors.get_ref()
	for id in _rows.keys():
		if not _live(id):
			_rows.erase(id)
			continue
		var row: Dictionary = _rows[id]
		var units: int = row["remainder"]+elapsed*row["bleeding"]
		@warning_ignore("integer_division")
		var damage: int = mini(actors.actor_view(id)["health"],units/Injuries.UNIT)
		if damage > 0 and not actors.apply_npc_injury_damage(id,damage):
			return false
		if not _live(id):
			_rows.erase(id)
		else:
			row["remainder"] = units%Injuries.UNIT
	_cursor = _now()
	return true

# Settlement requires a paid, current, synchronous debit callback.
func treat(id: int,debit: Callable) -> bool:
	if _clock == null or _clock.is_paused() or _cursor != _now() or bleeding(id) == 0 or not debit.is_valid():
		return false
	if not debit.call():
		return false
	_rows[id]["bleeding"] = 0
	_rows[id]["remainder"] = 0
	return true

# Trusted scheduler credits only a complete covered sleep interval after
# the same observer has confirmed actual stationary activity.
func recover(id: int,ticks: int) -> void:
	if _clock == null or _clock.is_paused() or _cursor != _now() or ticks <= 0 or ticks > Clock.TICKS_PER_DAY or not _rows.has(id) or not _live(id) or bleeding(id) != 0:
		return
	_rows[id]["burden"] = maxi(0,_rows[id]["burden"]-ticks)
	if _rows[id]["burden"] == 0:
		_rows.erase(id)

func checkpoint() -> Dictionary:
	if _clock == null or _actors.get_ref() == null or _cursor != _now():
		return {}
	var rows: Array = []
	var ids: Array = _rows.keys()
	ids.sort()
	for id in ids:
		if _live(id):
			var row: Dictionary = _rows[id].duplicate()
			row["id"] = id
			rows.append(row)
	return {"tick":_cursor,"records":rows}

func restore(data: Dictionary) -> bool:
	if _clock == null or _used or not _rows.is_empty() or data.size() != 2 or typeof(data.get("tick")) != TYPE_INT or data["tick"] != _now() or typeof(data.get("records")) != TYPE_ARRAY:
		return false
	var records: Array = data["records"]
	if records.size() > Registry.MAX_ENTITIES:
		return false
	var staged := {}
	var last: int = 0
	var actors: RefCounted = _actors.get_ref()
	if actors == null:
		return false
	for row in records:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 4:
			return false
		for key in ["id","burden","bleeding","remainder"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		var id: int = row["id"]
		if id <= last or not _live(id):
			return false
		var burden: int = row["burden"]
		if burden <= 0 or burden > (Registry.MAX_HEALTH-int(actors.actor_view(id)["health"]))*Injuries.UNIT or burden > Injuries.MAX_BURDEN:
			return false
		if row["bleeding"] != 0 and row["bleeding"] != Injuries._severity_for(burden):
			return false
		if row["remainder"] < 0 or row["remainder"] >= Injuries.UNIT or (row["bleeding"] == 0 and row["remainder"] != 0):
			return false
		staged[id] = {"burden":burden,"bleeding":row["bleeding"],"remainder":row["remainder"]}
		last = id
	_rows = staged
	_cursor = data["tick"]
	_used = true
	return true

func bleeding_ids() -> Array[int]:
	var ids: Array[int] = []
	for id in _rows:
		if _rows[id]["bleeding"] > 0 and _live(id):
			ids.append(id)
	ids.sort()
	return ids
