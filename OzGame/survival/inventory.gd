extends RefCounted
## Bounded authoritative count inventory. All transactions validate before commit.
## No node/UI, world access, implicit loot, equipment or per-item condition yet.
const Catalog = preload("res://survival/item_catalog.gd")
const MAX_CAPACITY: int = 1000000
const MAX_DELTA: int = 1000
const SCHEMA: int = 1
var _mass_limit: int = 0
var _volume_limit: int = 0
var _counts: Dictionary = {}

func configure(mass_g: Variant, volume_ml: Variant) -> bool:
	if _mass_limit != 0 or typeof(mass_g) != TYPE_INT or typeof(volume_ml) != TYPE_INT:
		return false
	if mass_g <= 0 or mass_g > MAX_CAPACITY or volume_ml <= 0 or volume_ml > MAX_CAPACITY:
		return false
	_mass_limit = int(mass_g)
	_volume_limit = int(volume_ml)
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
		if typeof(id) != TYPE_STRING or not Catalog.has_item(id):
			return false
		var amount: Variant = counts[id]
		if typeof(amount) != TYPE_INT or amount <= 0 or amount > Catalog.definition(id)["max_quantity"]:
			return false
	var used := _usage(counts)
	return used.x <= _mass_limit and used.y <= _volume_limit

func _candidate(changes: Dictionary) -> Dictionary:
	if _mass_limit == 0 or changes.is_empty() or changes.size() > Catalog.ITEMS.size():
		return {}
	var next: Dictionary = _counts.duplicate()
	for id in changes:
		if typeof(id) != TYPE_STRING or not Catalog.has_item(id):
			return {}
		var change: Variant = changes[id]
		if typeof(change) != TYPE_INT or change == 0 or change < -MAX_DELTA or change > MAX_DELTA:
			return {}
		var amount: int = quantity(id) + int(change)
		if amount < 0:
			return {}
		if amount == 0:
			next.erase(id)
		else:
			next[id] = amount
	if not _valid_counts(next):
		return {}
	return {"counts": next}

func apply(changes: Dictionary) -> bool:
	var result := _candidate(changes)
	if result.is_empty():
		return false
	_counts = result["counts"]
	return true

func transfer_to(other: RefCounted, id: String, amount: Variant) -> bool:
	# Both candidates are validated before either authority is changed.
	# Single-threaded simulation contract; no callbacks during commit.
	if other == null or other == self or other.get_script() != get_script():
		return false
	if typeof(amount) != TYPE_INT or amount <= 0 or amount > MAX_DELTA:
		return false
	var outgoing: Dictionary = {}
	var incoming: Dictionary = {}
	outgoing[id] = -int(amount)
	incoming[id] = int(amount)
	var source := _candidate(outgoing)
	var destination: Dictionary = other._candidate(incoming)
	if source.is_empty() or destination.is_empty():
		return false
	_counts = source["counts"]
	other._counts = destination["counts"]
	return true

func snapshot() -> Dictionary:
	if _mass_limit == 0:
		return {}
	return {"schema": SCHEMA, "mass_limit_g": _mass_limit, "volume_limit_ml": _volume_limit,
		"counts": _counts.duplicate()}

func restore(data: Dictionary) -> bool:
	# Restore only into a configured inventory with matching capacity policy.
	# Invalid or future schema never partially overwrites state.
	if _mass_limit == 0 or data.size() != 4:
		return false
	for key in ["schema", "mass_limit_g", "volume_limit_ml"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != SCHEMA or data["mass_limit_g"] != _mass_limit or data["volume_limit_ml"] != _volume_limit:
		return false
	if typeof(data.get("counts")) != TYPE_DICTIONARY:
		return false
	var candidate: Dictionary = data["counts"]
	if not _valid_counts(candidate):
		return false
	_counts = candidate.duplicate()
	return true
