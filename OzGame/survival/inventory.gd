extends RefCounted
## Bounded authoritative count inventory. All transactions validate before commit.
## Food-profile inventories track bounded, conserved freshness lots.
const Foods = preload("res://survival/food_catalog.gd")
const Catalog = preload("res://survival/item_catalog.gd")
const MAX_CAPACITY: int = 1000000
const MAX_DELTA: int = 1000
const SCHEMA: int = 1
const FOOD_SCHEMA: int = 2
const THERMAL_SCHEMA: int = 3
var _mass_limit: int = 0
var _volume_limit: int = 0
var _counts: Dictionary = {}
var _food_profile: bool = false
var _freshness: Dictionary = {}
var _thermal: bool = false
var _coolable: bool = false
# Eligible lots were present at the previous full-slot boundary.
var _resident: Dictionary = {}

func configure(mass_g: Variant, volume_ml: Variant, food_profile: bool = false, thermal: bool = false, coolable: bool = false) -> bool:
	if (thermal and not food_profile) or (coolable and not thermal) or _mass_limit != 0 or typeof(mass_g) != TYPE_INT or typeof(volume_ml) != TYPE_INT:
		return false
	if mass_g <= 0 or mass_g > MAX_CAPACITY or volume_ml <= 0 or volume_ml > MAX_CAPACITY:
		return false
	_mass_limit = int(mass_g)
	_volume_limit = int(volume_ml)
	_food_profile = food_profile
	_thermal = thermal
	_coolable = coolable
	return true

func quantity(id: String) -> int:
	return int(_counts.get(id, 0))

func _usage(counts: Dictionary) -> Vector2i:
	var mass: int = 0
	var volume: int = 0
	for id in counts:
		var spec: Dictionary = Catalog.definition(id)
		mass += int(spec["mass_g"]) * int(counts[id])
		volume += int(spec["volume_ml"]) * int(counts[id])
	return Vector2i(mass, volume)

func usage() -> Vector2i:
	return _usage(_counts)

func _valid_counts(counts: Dictionary) -> bool:
	if _mass_limit == 0 or counts.size() > Catalog.ITEMS.size():
		return false
	for id in counts:
		if typeof(id) != TYPE_STRING or not Catalog.has_item(id) or (id in Foods.IDS and not _food_profile):
			return false
		var amount: Variant = counts[id]
		if typeof(amount) != TYPE_INT or amount <= 0 or amount > Catalog.definition(id)["max_quantity"]:
			return false
	var used := _usage(counts)
	return used.x <= _mass_limit and used.y <= _volume_limit

func _candidate(changes: Dictionary, incoming_lots: Dictionary = {}) -> Dictionary:
	if _mass_limit == 0 or changes.is_empty() or changes.size() > Catalog.ITEMS.size():
		return {}
	var next: Dictionary = _counts.duplicate()
	var freshness: Dictionary = _freshness.duplicate(true)
	var resident: Dictionary = _resident.duplicate(true)
	for id in changes:
		if typeof(id) != TYPE_STRING or not Catalog.has_item(id) or (id in Foods.IDS and not _food_profile):
			return {}
		var change: Variant = changes[id]
		if typeof(change) != TYPE_INT or change == 0 or change < -MAX_DELTA or change > MAX_DELTA:
			return {}
		var amount: int = quantity(id) + int(change)
		if amount < 0:
			return {}
		if id in Foods.IDS:
			var lots: Array = freshness.get(id,Foods.empty_lots(id,_thermal))
			if change > 0:
				if incoming_lots.has(id):
					for i in range(lots.size()):
						lots[i] += incoming_lots[id][i]
				else:
					lots[lots.size()-1] += change
			else:
				var remaining: int = -change
				for i in range(lots.size()):
					var used: int = mini(remaining,lots[i])
					lots[i] -= used
					if resident.has(id):
						resident[id][i] = maxi(0,resident[id][i]-used)
					remaining -= used
				if remaining != 0:
					return {}
			if amount == 0:
				freshness.erase(id)
				resident.erase(id)
			else:
				freshness[id] = lots
		if amount == 0:
			next.erase(id)
		else:
			next[id] = amount
	for id in resident.keys():
		if not _has_positive(resident[id]):
			resident.erase(id)
	if not _valid_counts(next) or not _valid_freshness(next,freshness) or not _valid_resident(freshness,resident):
		return {}
	return {"counts": next,"freshness":freshness,"resident":resident}

func apply(changes: Dictionary) -> bool:
	var result := _candidate(changes)
	if result.is_empty():
		return false
	_counts = result["counts"]
	_freshness = result["freshness"]
	_resident = result["resident"]
	return true

func transfer_to(other: RefCounted, id: String, amount: Variant) -> bool:
	# Both candidates are validated before either authority is changed.
	# Single-threaded simulation contract; no callbacks during commit.
	if other == null or other == self or other.get_script() != get_script() or other._food_profile != _food_profile or other._thermal != _thermal:
		return false
	if typeof(amount) != TYPE_INT or amount <= 0 or amount > MAX_DELTA:
		return false
	var outgoing: Dictionary = {}
	var incoming: Dictionary = {}
	outgoing[id] = -int(amount)
	incoming[id] = int(amount)
	var source := _candidate(outgoing)
	if source.is_empty():
		return false
	var moved: Dictionary = {}
	if id in Foods.IDS:
		var remaining_lots: Array = source["freshness"].get(id,Foods.empty_lots(id,_thermal))
		var lots: Array = _freshness[id].duplicate()
		for i in range(lots.size()):
			lots[i] -= remaining_lots[i]
		moved[id] = lots
	var destination: Dictionary = other._candidate(incoming,moved)
	if destination.is_empty():
		return false
	_counts = source["counts"]
	_freshness = source["freshness"]
	_resident = source["resident"]
	other._counts = destination["counts"]
	other._freshness = destination["freshness"]
	other._resident = destination["resident"]
	return true

func snapshot() -> Dictionary:
	if _mass_limit == 0:
		return {}
	var state := {"schema": THERMAL_SCHEMA if _thermal else (FOOD_SCHEMA if _food_profile else SCHEMA), "mass_limit_g": _mass_limit, "volume_limit_ml": _volume_limit,
		"counts": _counts.duplicate()}
	if _food_profile:
		state["freshness"] = _freshness.duplicate(true)
	if _thermal:
		state["resident"] = _resident.duplicate(true)
	return state

func restore(data: Dictionary) -> bool:
	# Restore only into a configured inventory with matching capacity policy.
	# Invalid or future schema never partially overwrites state.
	if _mass_limit == 0 or data.size() != (6 if _thermal else (5 if _food_profile else 4)):
		return false
	for key in ["schema", "mass_limit_g", "volume_limit_ml"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != (THERMAL_SCHEMA if _thermal else (FOOD_SCHEMA if _food_profile else SCHEMA)) or data["mass_limit_g"] != _mass_limit or data["volume_limit_ml"] != _volume_limit:
		return false
	if typeof(data.get("counts")) != TYPE_DICTIONARY:
		return false
	var candidate: Dictionary = data["counts"]
	var lots: Variant = data.get("freshness") if _food_profile else {}
	var resident: Variant = data.get("resident") if _thermal else {}
	if typeof(lots) != TYPE_DICTIONARY or typeof(resident) != TYPE_DICTIONARY or not _valid_counts(candidate) or not _valid_freshness(candidate,lots) or not _valid_resident(lots,resident):
		return false
	_counts = candidate.duplicate()
	_freshness = lots.duplicate(true)
	_resident = resident.duplicate(true)
	return true

# Every batch count is represented exactly once and only known food can age.
func _valid_freshness(counts: Dictionary,lots: Dictionary) -> bool:
	if not _food_profile:
		return lots.is_empty()
	for id in lots:
		if typeof(id) != TYPE_STRING or id not in Foods.IDS or not counts.has(id) or typeof(lots[id]) != TYPE_ARRAY or lots[id].size() != Foods.DAYS[id]*(Foods.UNITS_PER_DAY if _thermal else 1):
			return false
		var total: int = 0
		for amount in lots[id]:
			if typeof(amount) != TYPE_INT or amount < 0 or amount > counts[id]:
				return false
			total += amount
		if total != counts[id]:
			return false
	for id in Foods.IDS:
		if counts.has(id) != lots.has(id):
			return false
	return true

# Only the trusted day-boundary scheduler calls this; no elapsed-time loop.
func _settle_food_day() -> void:
	if _thermal:
		return
	for id in _freshness.keys():
		var lots: Array = _freshness[id]
		var expired: int = lots.pop_front()
		lots.append(0)
		_counts[id] -= expired
		if _counts[id] == 0:
			_counts.erase(id)
			_freshness.erase(id)

func uses_food_profile() -> bool:
	return _food_profile

static func _has_positive(values: Array) -> bool:
	for amount in values:
		if amount > 0:
			return true
	return false

func _valid_resident(lots: Dictionary,resident: Dictionary) -> bool:
	if not _coolable:
		return resident.is_empty()
	for id in resident:
		if id not in Foods.FRESH or not lots.has(id) or typeof(resident[id]) != TYPE_ARRAY or resident[id].size() != lots[id].size():
			return false
		var total: int = 0
		for i in range(resident[id].size()):
			var amount: Variant = resident[id][i]
			if typeof(amount) != TYPE_INT or amount < 0 or amount > lots[id][i]:
				return false
			total += amount
		if total == 0:
			return false
	return true

# Select the earliest-expiring eligible portions across all fresh species,
# breaking ties by fixed catalog order. Mid-slot arrivals never get cooling
# retroactively; dried food remains shelf-stable under the original policy.
func _settle_food_slot(powered: bool = false) -> void:
	if not _thermal:
		return
	var cooled: Dictionary = {}
	var budget: int = Foods.COLD_CAPACITY if powered and _coolable else 0
	if budget > 0:
		for i in range(5*Foods.UNITS_PER_DAY):
			for id in Foods.FRESH:
				if not _resident.has(id) or i >= _resident[id].size():
					continue
				var amount: int = mini(budget,_resident[id][i])
				if amount > 0:
					if not cooled.has(id):
						cooled[id] = Foods.empty_lots(id,true)
					cooled[id][i] = amount
					budget -= amount
			if budget == 0:
				break
	var next: Dictionary = {}
	var next_resident: Dictionary = {}
	for id in _freshness:
		var aged: Array = Foods.empty_lots(id,true)
		var cool_lots: Array = cooled.get(id,Foods.empty_lots(id,true))
		var total: int = 0
		for i in range(_freshness[id].size()):
			var cold: int = cool_lots[i]
			var warm: int = _freshness[id][i]-cold
			if i >= 1 and cold > 0:
				aged[i-1] += cold
				total += cold
			if i >= 2 and warm > 0:
				aged[i-2] += warm
				total += warm
		if total > 0:
			next[id] = aged
			_counts[id] = total
			if _coolable and id in Foods.FRESH:
				next_resident[id] = aged.duplicate()
		else:
			_counts.erase(id)
	_freshness = next
	_resident = next_resident

func uses_thermal_profile() -> bool:
	return _thermal
