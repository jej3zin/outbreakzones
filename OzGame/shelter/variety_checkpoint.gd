extends RefCounted
## H06f: v3 topology, species-aware plots, lossless migration from schemas 5–11.
const Previous = preload("res://shelter/seed_checkpoint.gd")
const Full = preload("res://shelter/agriculture_checkpoint.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Catalog = preload("res://survival/item_catalog.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 12

static func _full(world: Dictionary) -> Dictionary:
	return Full.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, grid: RefCounted, farm: RefCounted, player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_crop_varieties() or survival.uses_food_profile():
		return {}
	var complete: Dictionary = Full.capture(sim,survival,site,bases,upkeep,grid,farm,player)
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}

static func _upgrade(complete: Dictionary, source: Dictionary) -> void:
	var play: Dictionary = Previous._play_section(complete)
	play["topology"] = Policy.VARIETY_VERSION
	play["survival"]["supplies"]["containers"].append(Policy.variety_source_row(source))
	complete["agriculture"]["schema"] = Farm.VARIETY_SCHEMA

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] == SCHEMA:
		if state.size() != 2 or typeof(state.get("agriculture_state")) != TYPE_DICTIONARY or state["agriculture_state"].get("schema") != Full.SCHEMA:
			return {}
		var world: Dictionary = Full.restore(state["agriculture_state"])
		return world if not world.is_empty() and world["survival"].uses_crop_varieties() and not world["survival"].uses_food_profile() else {}
	var old: Dictionary = Previous.restore(state)
	if old.is_empty():
		return {}
	var complete: Dictionary = _full(old)
	if complete.is_empty():
		return {}
	_upgrade(complete,Policy.STARTER_VARIETIES)
	for plot in complete["agriculture"]["plots"]:
		plot["seed_id"] = "seed"
	return restore({"schema":SCHEMA,"agriculture_state":complete})

# Preserve the complete v2 payload and store only the new inventory counts and
# all actual plots in the extension. No lossy clamping of species maturity.
static func split(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA or restore(state).is_empty():
		return {}
	var complete: Dictionary = state["agriculture_state"].duplicate(true)
	var play: Dictionary = Previous._play_section(complete)
	play["topology"] = Policy.SEED_VERSION
	var supplies: Dictionary = play["survival"]["supplies"]
	var source: Dictionary = supplies["containers"].pop_back()["inventory"]["counts"]
	var inventories: Array = [supplies["pack"]]
	for row in supplies["containers"]:
		inventories.append(row["inventory"])
	var amounts: Array = []
	for inventory in inventories:
		for item in Crops.VARIANT_IDS:
			amounts.append(inventory["counts"].get(item,0))
			inventory["counts"].erase(item)
	var maintenance: Dictionary = Previous._maintenance_section(complete)["maintenance"]
	var stocks: Array = []
	var base_seeds: Array = []
	for row in maintenance["stocks"]:
		var counts: Dictionary = row["inventory"]["counts"]
		var carrot: int = counts.get("seed_carrot",0)
		var corn: int = counts.get("seed_corn",0)
		if carrot > 0 or corn > 0:
			base_seeds.append({"id":row["id"],"carrot":carrot,"corn":corn})
		for item in Crops.VARIANT_IDS:
			counts.erase(item)
		if not counts.is_empty():
			stocks.append(row)
	maintenance["stocks"] = stocks
	var plots: Array = complete["agriculture"]["plots"]
	complete["agriculture"]["plots"] = []
	complete["agriculture"]["schema"] = Farm.SCHEMA
	var legacy := {"schema":Previous.SCHEMA,"agriculture_state":complete}
	return {"legacy":legacy,"amounts":amounts,"source":source,"base_seeds":base_seeds,"plots":plots} if not Previous.restore(legacy).is_empty() else {}

static func _quantity(item: String, value: Variant, allow_zero: bool) -> bool:
	return Catalog.has_item(item) and typeof(value) == TYPE_INT and value >= (0 if allow_zero else 1) and value <= Catalog.definition(item)["max_quantity"]

static func combine(legacy: Dictionary, amounts: Array, source: Dictionary, base_seeds: Array, plots: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or amounts.size() != 10 or base_seeds.size() > Bases.MAX_BASES or plots.size() > Farm.MAX_PLOTS:
		return {}
	var old: Dictionary = Previous.restore(legacy)
	if old.is_empty() or not old["agriculture"].snapshot()["plots"].is_empty():
		return {}
	for i in range(amounts.size()):
		if not _quantity(Crops.VARIANT_IDS[i%2],amounts[i],true):
			return {}
	for item in source:
		if typeof(item) != TYPE_STRING or not _quantity(item,source[item],false):
			return {}
	var complete: Dictionary = legacy["agriculture_state"].duplicate(true)
	var supplies: Dictionary = Previous._play_section(complete)["survival"]["supplies"]
	var inventories: Array = [supplies["pack"]]
	for row in supplies["containers"]:
		inventories.append(row["inventory"])
	for i in range(inventories.size()):
		for j in range(2):
			if amounts[i*2+j] > 0:
				inventories[i]["counts"][Crops.VARIANT_IDS[j]] = amounts[i*2+j]
	var maintenance: Dictionary = Previous._maintenance_section(complete)["maintenance"]
	var by_id: Dictionary = {}
	for row in maintenance["stocks"]:
		by_id[row["id"]] = row
	var prior: int = 0
	for row in base_seeds:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 3 or typeof(row.get("id")) != TYPE_INT or not _quantity("seed_carrot",row.get("carrot"),true) or not _quantity("seed_corn",row.get("corn"),true):
			return {}
		var id: int = row["id"]
		if id <= prior or old["bases"].base_view(id).is_empty() or row["carrot"]+row["corn"] == 0:
			return {}
		if not by_id.has(id):
			by_id[id] = {"id":id,"inventory":{"schema":1,"mass_limit_g":Maintenance.STOCK_MASS,"volume_limit_ml":Maintenance.STOCK_VOLUME,"counts":{}}}
		if row["carrot"] > 0:
			by_id[id]["inventory"]["counts"]["seed_carrot"] = row["carrot"]
		if row["corn"] > 0:
			by_id[id]["inventory"]["counts"]["seed_corn"] = row["corn"]
		prior = id
	var ordered: Array = []
	var ids: Array = by_id.keys()
	ids.sort()
	for id in ids:
		ordered.append(by_id[id])
	maintenance["stocks"] = ordered
	_upgrade(complete,source)
	complete["agriculture"]["plots"] = plots.duplicate(true)
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
