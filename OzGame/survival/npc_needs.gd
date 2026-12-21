extends RefCounted
## Individual needs storage. Simulation owns actor eligibility and clock.
const P = preload("res://survival/physiology.gd")
const MAX_ACTORS: int = 256
var _records: Dictionary = {}

func register_actor(actor_id: int, tick: int) -> bool:
	if actor_id <= 0 or actor_id > 2147483647 or tick < 0 or _records.has(actor_id) or _records.size() >= MAX_ACTORS:
		return false
	_records[actor_id] = {"tick": tick, "values": Vector4i(0,0,P.LIMIT,P.LIMIT)}
	return true

func remove_actor(actor_id: int) -> bool:
	return _records.erase(actor_id)

func view(actor_id: int) -> Dictionary:
	if not _records.has(actor_id):
		return {}
	return _records[actor_id].duplicate(true)

func advance(actor_id: int, tick: int, activity: int) -> bool:
	if not _records.has(actor_id):
		return false
	var record: Dictionary = _records[actor_id]
	var elapsed: int = tick - int(record["tick"])
	if elapsed < 0:
		return false
	# Every unchanged activity saturates all four meters within one day.
	# Bound arithmetic even after a long coarse simulation interval.
	elapsed = mini(elapsed,P.LIMIT)
	var old: Vector4i = record["values"]
	var next := P.advance(old.x,old.y,old.z,old.w,elapsed,activity)
	if next.x < 0:
		return false
	record["tick"] = tick
	record["values"] = next
	return true

## JSON-compatible snapshot; no engine-specific vector serialization.
func snapshot() -> Dictionary:
	var rows: Array = []
	var ids: Array = _records.keys()
	ids.sort()
	for actor_id in ids:
		var record: Dictionary = _records[actor_id]
		var v: Vector4i = record["values"]
		rows.append({"id": actor_id, "tick": record["tick"], "hunger": v.x, "thirst": v.y, "energy": v.z, "stamina": v.w})
	return {"schema": 1, "records": rows}

static func _valid_integer(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	if typeof(value) == TYPE_FLOAT and (not is_finite(value) or floor(value) != value):
		return false
	return value >= low and value <= high

func restore(data: Dictionary, current_tick: int) -> bool:
	if current_tick < 0 or not _valid_integer(data.get("schema"),1,1):
		return false
	var rows: Variant = data.get("records")
	if not rows is Array or rows.size() > MAX_ACTORS:
		return false
	var candidate: Dictionary = {}
	for row in rows:
		if not row is Dictionary:
			return false
		if not _valid_integer(row.get("id"),1,2147483647) or not _valid_integer(row.get("tick"),0,current_tick):
			return false
		var actor_id: int = int(row["id"])
		if candidate.has(actor_id):
			return false
		for field in ["hunger","thirst","energy","stamina"]:
			if not _valid_integer(row.get(field),0,P.LIMIT):
				return false
		candidate[actor_id] = {"tick": int(row["tick"]), "values": Vector4i(int(row["hunger"]),int(row["thirst"]),int(row["energy"]),int(row["stamina"]))}
	_records = candidate
	return true

## R2 DEV ration threshold; exact relief shared with the player's needs.
const FoodCatalog = preload("res://survival/food_catalog.gd")
const PlayerNeeds = preload("res://survival/needs.gd")
const RATION_TRIGGER: int = P.LIMIT*9/10

func consume_ration(id: int, item: String, debit: Callable) -> bool:
	if not _records.has(id) or not debit.is_valid():
		return false
	var old: Vector4i = _records[id]["values"]
	var next := old
	if item == "water" and old.y >= RATION_TRIGGER:
		next.y = maxi(0,old.y-PlayerNeeds.WATER_RELIEF)
	elif FoodCatalog.RELIEF.has(item) and old.x >= RATION_TRIGGER:
		next.x = maxi(0,old.x-FoodCatalog.RELIEF[item])
	else:
		return false
	# Single-threaded debit is the only fallible operation after validation.
	# No relief without a successful physical stock mutation.
	if not debit.call():
		return false
	_records[id]["values"] = next
	return true
