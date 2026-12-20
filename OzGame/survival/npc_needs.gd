extends RefCounted
## Individual needs storage. Simulation owns actor eligibility and clock.
const P = preload("res://survival/physiology.gd")
const MAX_ACTORS: int = 256
var _records: Dictionary = {}

func register_actor(actor_id: int, tick: int) -> bool:
	if actor_id <= 0 or tick < 0 or _records.has(actor_id) or _records.size() >= MAX_ACTORS:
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
	var old: Vector4i = record["values"]
	var next := P.advance(old.x,old.y,old.z,old.w,elapsed,activity)
	if next.x < 0:
		return false
	record["tick"] = tick
	record["values"] = next
	return true
