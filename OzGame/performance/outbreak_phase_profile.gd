extends RefCounted
## Bounded, opt-in CPU wall-time measurements. No simulation authority.
const LIMIT: int = 4096
const NAMES: Array[String] = ["sync","attack_gap","simulation","world_refresh","npc_refresh","total"]
var _rows: Array = []
var _dropped: int = 0

func record(category: String, presented: bool, durations: Array) -> bool:
	if category not in ["ordinary","ai","regional_ai"] or durations.size() != NAMES.size():
		return false
	for value in durations:
		if typeof(value) != TYPE_INT or value < 0:
			return false
	if _rows.size() >= LIMIT:
		_dropped += 1
		return false
	_rows.append({"category":category,"presented":presented,"durations":durations.duplicate()})
	return true

static func _stats(values: Array[int]) -> Dictionary:
	if values.is_empty():
		return {"samples":0}
	values.sort()
	return {"samples":values.size(),"p50_us":values[ceili(values.size()*0.50)-1],
		"p95_us":values[ceili(values.size()*0.95)-1],"p99_us":values[ceili(values.size()*0.99)-1],"max_us":values[-1]}

func report() -> Dictionary:
	var groups: Dictionary = {}
	for category in ["all","ordinary","ai","regional_ai","presented","not_presented"]:
		var stats: Dictionary = {}
		for index in range(NAMES.size()):
			var values: Array[int] = []
			for row in _rows:
				if category == "all" or row["category"] == category or (category == "presented" and row["presented"]) or (category == "not_presented" and not row["presented"]):
					values.append(row["durations"][index])
			stats[NAMES[index]] = _stats(values)
		groups[category] = stats
	return {"schema":1,"scope":"CPU wall time of scene phases; excludes engine/render/sleep; profile overhead included","samples":_rows.size(),"dropped":_dropped,"groups":groups}
