extends RefCounted
## Schema 13: topology 4 and exact food lots across all inventories.
const Previous = preload("res://shelter/variety_checkpoint.gd")
const Seed = preload("res://shelter/seed_checkpoint.gd")
const Full = preload("res://shelter/agriculture_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const Catalog = preload("res://survival/item_catalog.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 13
const SOURCE_COUNT: int = 5
const MAX_SLOT: int = SOURCE_COUNT+Bases.MAX_BASES

static func _inventories(complete: Dictionary) -> Dictionary:
	var supplies: Dictionary = Seed._play_section(complete)["survival"]["supplies"]
	var result: Dictionary = {0:supplies["pack"]}
	for row in supplies["containers"]:
		result[row["id"]] = row["inventory"]
	for row in Seed._maintenance_section(complete)["maintenance"]["stocks"]:
		result[SOURCE_COUNT+row["id"]] = row["inventory"]
	return result

static func _enable(complete: Dictionary) -> void:
	Seed._play_section(complete)["topology"] = Policy.FOOD_VERSION
	for inv in _inventories(complete).values():
		inv["schema"] = Inventory.FOOD_SCHEMA
		inv["freshness"] = {}

static func capture(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_food_profile() or survival.uses_thermal_profile():
		return {}
	var complete: Dictionary = Full.capture(sim,survival,site,bases,upkeep,grid,farm,player)
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] == SCHEMA:
		if state.size() != 2 or typeof(state.get("agriculture_state")) != TYPE_DICTIONARY or state["agriculture_state"].get("schema") != Full.SCHEMA:
			return {}
		var world: Dictionary = Full.restore(state["agriculture_state"])
		return world if not world.is_empty() and world["survival"].uses_food_profile() and not world["survival"].uses_thermal_profile() else {}
	var old: Dictionary = Previous.restore(state)
	if old.is_empty():
		return {}
	var complete: Dictionary = Previous._full(old)
	if complete.is_empty():
		return {}
	# Legacy food has no known age or species. Keep it generic and unchanged.
	_enable(complete)
	return restore({"schema":SCHEMA,"agriculture_state":complete})

static func split(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA or restore(state).is_empty():
		return {}
	var complete: Dictionary = state["agriculture_state"].duplicate(true)
	Seed._play_section(complete)["topology"] = Policy.VARIETY_VERSION
	var inventories: Dictionary = _inventories(complete)
	var slots: Array = inventories.keys()
	slots.sort()
	var rows: Array = []
	for slot in slots:
		var inv: Dictionary = inventories[slot]
		if not inv["freshness"].is_empty():
			rows.append({"slot":slot,"lots":inv["freshness"]})
		for item in Foods.IDS:
			inv["counts"].erase(item)
		inv.erase("freshness")
		inv["schema"] = Inventory.SCHEMA
	var maintenance: Dictionary = Seed._maintenance_section(complete)["maintenance"]
	var stocks: Array = []
	for row in maintenance["stocks"]:
		if not row["inventory"]["counts"].is_empty():
			stocks.append(row)
	maintenance["stocks"] = stocks
	var legacy := {"schema":Previous.SCHEMA,"agriculture_state":complete}
	return {"legacy":legacy,"rows":rows} if not Previous.restore(legacy).is_empty() else {}

static func combine(legacy: Dictionary,rows: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or rows.size() > MAX_SLOT+1:
		return {}
	var old: Dictionary = Previous.restore(legacy)
	if old.is_empty():
		return {}
	var complete: Dictionary = legacy["agriculture_state"].duplicate(true)
	_enable(complete)
	var inventories: Dictionary = _inventories(complete)
	var maintenance: Dictionary = Seed._maintenance_section(complete)["maintenance"]
	var previous: int = -1
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("slot")) != TYPE_INT or typeof(row.get("lots")) != TYPE_DICTIONARY or row["lots"].is_empty():
			return {}
		var slot: int = row["slot"]
		if slot <= previous or slot > MAX_SLOT:
			return {}
		if not inventories.has(slot):
			if slot <= SOURCE_COUNT or old["bases"].base_view(slot-SOURCE_COUNT).is_empty():
				return {}
			var inv := {"schema":Inventory.FOOD_SCHEMA,"mass_limit_g":Maintenance.STOCK_MASS,"volume_limit_ml":Maintenance.STOCK_VOLUME,"counts":{},"freshness":{}}
			inventories[slot] = inv
			maintenance["stocks"].append({"id":slot-SOURCE_COUNT,"inventory":inv})
		var inventory: Dictionary = inventories[slot]
		var lots: Dictionary = row["lots"]
		for item in lots:
			if typeof(item) != TYPE_STRING or item not in Foods.IDS or typeof(lots[item]) != TYPE_ARRAY or lots[item].size() != Foods.DAYS[item]:
				return {}
			var total: int = 0
			var limit: int = Catalog.definition(item)["max_quantity"]
			for amount in lots[item]:
				if typeof(amount) != TYPE_INT or amount < 0 or amount > limit:
					return {}
				total += amount
			if total <= 0 or total > limit:
				return {}
			inventory["counts"][item] = total
			inventory["freshness"][item] = lots[item].duplicate()
		previous = slot
	maintenance["stocks"].sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a["id"] < b["id"])
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
