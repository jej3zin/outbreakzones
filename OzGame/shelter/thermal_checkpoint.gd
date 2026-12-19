extends RefCounted
## Schema 14: thermal lots and electrically powered refrigerated storage.
const Previous = preload("res://shelter/food_checkpoint.gd")
const Variety = preload("res://shelter/variety_checkpoint.gd")
const Seed = preload("res://shelter/seed_checkpoint.gd")
const Full = preload("res://shelter/agriculture_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Power = preload("res://shelter/base_power.gd")
const Session = preload("res://survival/session.gd")
const Climate = preload("res://world/climate.gd")
const SCHEMA: int = 14
const MAX_LOTS: int = (Previous.MAX_SLOT+1)*4*20

static func _power(complete: Dictionary) -> Dictionary:
	return complete["power_state"]["power"]

static func _enable(complete: Dictionary) -> void:
	Seed._play_section(complete)["topology"] = Policy.THERMAL_VERSION
	var power: Dictionary = _power(complete)
	power["schema"] = Power.THERMAL_SCHEMA
	for row in power["grids"]:
		row["cold_requested"] = false
		row["cold_enabled"] = false
		row["cold_served"] = false
	# Preserve the exact pre-existing warm expiry midnight, including an
	# upgrade mid-day. Old lots are not granted any prior cold residency.
	var phase: int = posmod(power["slot"],Climate.SLOTS_PER_DAY)
	for inv in Previous._inventories(complete).values():
		inv["schema"] = Inventory.THERMAL_SCHEMA
		inv["resident"] = {}
		for item in inv["freshness"].keys():
			var original: Array = inv["freshness"][item]
			var thermal: Array = Foods.empty_lots(item,true)
			for i in range(original.size()):
				thermal[(i+1)*Foods.UNITS_PER_DAY-phase*2-1] = original[i]
			inv["freshness"][item] = thermal

static func capture(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_thermal_profile() or survival.uses_water_profile():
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
		return world if not world.is_empty() and world["survival"].uses_thermal_profile() and not world["survival"].uses_water_profile() else {}
	var old: Dictionary = Previous.restore(state)
	if old.is_empty():
		return {}
	var complete: Dictionary = Variety._full(old)
	if complete.is_empty():
		return {}
	_enable(complete)
	return restore({"schema":SCHEMA,"agriculture_state":complete})

static func split(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA or restore(state).is_empty():
		return {}
	var complete: Dictionary = state["agriculture_state"].duplicate(true)
	Seed._play_section(complete)["topology"] = Policy.FOOD_VERSION
	var inventories: Dictionary = Previous._inventories(complete)
	var slots: Array = inventories.keys()
	slots.sort()
	var lots: Array = []
	for slot in slots:
		var inv: Dictionary = inventories[slot]
		for code in range(Foods.IDS.size()):
			var item: String = Foods.IDS[code]
			if not inv["freshness"].has(item):
				continue
			var resident: Array = inv["resident"].get(item,Foods.empty_lots(item,true))
			for i in range(inv["freshness"][item].size()):
				var amount: int = inv["freshness"][item][i]
				if amount > 0:
					lots.append({"slot":slot,"item":code,"units":i+1,"count":amount,"resident":resident[i]})
			inv["counts"].erase(item)
		inv["schema"] = Inventory.FOOD_SCHEMA
		inv["freshness"] = {}
		inv.erase("resident")
	var maintenance: Dictionary = Seed._maintenance_section(complete)["maintenance"]
	var stocks: Array = []
	for row in maintenance["stocks"]:
		if not row["inventory"]["counts"].is_empty():
			stocks.append(row)
	maintenance["stocks"] = stocks
	var power: Dictionary = _power(complete)
	var grids: Array = []
	var fridges: Array = []
	for row in power["grids"]:
		if (row["installed"] & Power.Device.FRIDGE) != 0:
			var flags: int = 1 | (2 if (row["active"] & Power.Device.FRIDGE) != 0 else 0) | (4 if row["cold_requested"] else 0) | (8 if row["cold_enabled"] else 0) | (16 if row["cold_served"] else 0)
			fridges.append({"id":row["id"],"flags":flags})
		row["installed"] &= Power.DEVICE_MASK
		row["active"] &= Power.DEVICE_MASK
		row.erase("cold_requested")
		row.erase("cold_enabled")
		row.erase("cold_served")
		if row["installed"] != 0:
			grids.append(row)
	power["schema"] = Power.SCHEMA
	power["grids"] = grids
	var legacy := {"schema":Previous.SCHEMA,"agriculture_state":complete}
	return {"legacy":legacy,"lots":lots,"fridges":fridges} if not Previous.restore(legacy).is_empty() else {}

static func combine(legacy: Dictionary,lots: Array,fridges: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or lots.size() > MAX_LOTS or fridges.size() > Bases.MAX_BASES:
		return {}
	var old: Dictionary = Previous.restore(legacy)
	if old.is_empty():
		return {}
	var complete: Dictionary = legacy["agriculture_state"].duplicate(true)
	for inv in Previous._inventories(complete).values():
		if not inv["freshness"].is_empty():
			return {}
	_enable(complete)
	var inventories: Dictionary = Previous._inventories(complete)
	var maintenance: Dictionary = Seed._maintenance_section(complete)["maintenance"]
	var previous: int = -1
	for lot in lots:
		if typeof(lot) != TYPE_DICTIONARY or lot.size() != 5:
			return {}
		for field in ["slot","item","units","count","resident"]:
			if typeof(lot.get(field)) != TYPE_INT:
				return {}
		var slot: int = lot["slot"]
		var code: int = lot["item"]
		var units: int = lot["units"]
		var count: int = lot["count"]
		var resident: int = lot["resident"]
		if slot < 0 or slot > Previous.MAX_SLOT or code < 0 or code >= Foods.IDS.size() or count <= 0 or count > 20 or resident < 0 or resident > count:
			return {}
		var item: String = Foods.IDS[code]
		if units < 1 or units > Foods.DAYS[item]*Foods.UNITS_PER_DAY or resident > 0 and (slot <= Previous.SOURCE_COUNT or item not in Foods.FRESH):
			return {}
		var key: int = slot*10000+code*1000+units
		if key <= previous:
			return {}
		if not inventories.has(slot):
			if slot <= Previous.SOURCE_COUNT or old["bases"].base_view(slot-Previous.SOURCE_COUNT).is_empty():
				return {}
			var inv := {"schema":Inventory.THERMAL_SCHEMA,"mass_limit_g":Maintenance.STOCK_MASS,"volume_limit_ml":Maintenance.STOCK_VOLUME,"counts":{},"freshness":{},"resident":{}}
			inventories[slot] = inv
			maintenance["stocks"].append({"id":slot-Previous.SOURCE_COUNT,"inventory":inv})
		var inv: Dictionary = inventories[slot]
		var total: int = inv["counts"].get(item,0)+count
		if total > 20:
			return {}
		inv["counts"][item] = total
		if not inv["freshness"].has(item):
			inv["freshness"][item] = Foods.empty_lots(item,true)
		inv["freshness"][item][units-1] = count
		if resident > 0:
			if not inv["resident"].has(item):
				inv["resident"][item] = Foods.empty_lots(item,true)
			inv["resident"][item][units-1] = resident
		previous = key
	maintenance["stocks"].sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a["id"] < b["id"])
	var power: Dictionary = _power(complete)
	var by_id: Dictionary = {}
	for row in power["grids"]:
		by_id[row["id"]] = row
	previous = 0
	for fridge in fridges:
		if typeof(fridge) != TYPE_DICTIONARY or fridge.size() != 2 or typeof(fridge.get("id")) != TYPE_INT or typeof(fridge.get("flags")) != TYPE_INT:
			return {}
		var id: int = fridge["id"]
		var flags: int = fridge["flags"]
		if id <= previous or old["bases"].base_view(id).is_empty() or flags < 1 or flags > 31 or (flags & 1) == 0:
			return {}
		if not by_id.has(id):
			by_id[id] = {"id":id,"installed":0,"active":0,"requested":false,"enabled":false,"charge":0,"generated":0,"served":false}
		var row: Dictionary = by_id[id]
		row["installed"] |= Power.Device.FRIDGE
		if (flags & 2) != 0:
			row["active"] |= Power.Device.FRIDGE
		row["cold_requested"] = (flags & 4) != 0
		row["cold_enabled"] = (flags & 8) != 0
		row["cold_served"] = (flags & 16) != 0
		previous = id
	var ordered: Array = by_id.keys()
	ordered.sort()
	power["grids"] = []
	for id in ordered:
		power["grids"].append(by_id[id])
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
