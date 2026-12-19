extends RefCounted
## H06g gameplay parameters; not real-world food safety guidance.
const IDS: Array[String] = ["food_fresh","food_carrot","food_corn","food_dried"]
# Remaining midnight boundaries, not wall-clock seconds.
const DAYS: Dictionary = {"food_fresh":4,"food_carrot":5,"food_corn":3,"food_dried":20}
const RELIEF: Dictionary = {"food":27000,"food_fresh":27000,"food_carrot":18000,"food_corn":27000,"food_dried":27000}
const FRESH: Array[String] = ["food_fresh","food_carrot","food_corn"]
const BUCKET_COUNT: int = 32
# One thermal unit is two hours of normal ageing. Each four-hour slot
# consumes two units warm or one unit in a powered cold compartment.
const UNITS_PER_DAY: int = 12
const COLD_CAPACITY: int = 12

static func empty_lots(id: String,thermal: bool = false) -> Array:
	var result: Array = []
	result.resize(DAYS.get(id,0)*(UNITS_PER_DAY if thermal else 1))
	result.fill(0)
	return result

static func earliest(lots: Dictionary) -> String:
	var best: String = ""
	var remaining: int = 2147483647
	for id in IDS:
		if not lots.has(id):
			continue
		for i in range(lots[id].size()):
			if lots[id][i] > 0:
				if i < remaining:
					best = id
					remaining = i
				break
	return best

static func remaining_days(lots: Dictionary,id: String) -> int:
	if not lots.has(id):
		return 0
	for i in range(lots[id].size()):
		if lots[id][i] > 0:
			return i+1
	return 0

static func remaining_hours(lots: Dictionary,id: String) -> int:
	return remaining_days(lots,id)*2
