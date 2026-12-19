extends RefCounted
## Schema 11: complete Shelter state with topology 2 and native seed inventory.
const Previous = preload("res://shelter/agriculture_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Catalog = preload("res://survival/item_catalog.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 11

# Helpers receive only already validated complete schema-10 projections.
static func _maintenance_section(state: Dictionary) -> Dictionary:
	return state["power_state"]["reinforcement_state"]["maintenance_state"]

static func _play_section(state: Dictionary) -> Dictionary:
	return _maintenance_section(state)["bases"]["shelter"]

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, grid: RefCounted, farm: RefCounted, player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_seed_catalog() or survival.uses_crop_varieties():
		return {}
	var complete: Dictionary = Previous.capture(sim,survival,site,bases,upkeep,grid,farm,player)
	if complete.is_empty():
		return {}
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] == SCHEMA:
		if state.size() != 2 or typeof(state.get("agriculture_state")) != TYPE_DICTIONARY or state["agriculture_state"].get("schema") != Previous.SCHEMA:
			return {}
		var world: Dictionary = Previous.restore(state["agriculture_state"])
		if world.is_empty() or not world["survival"].uses_seed_catalog() or world["survival"].uses_crop_varieties():
			return {}
		return world
	if state["schema"] not in [5,6,7,8,9,Previous.SCHEMA]:
		return {}
	var legacy: Dictionary = Previous.restore(state)
	if legacy.is_empty() or legacy["survival"].uses_seed_catalog():
		return {}
	# Legacy formats lack the dedicated seed cache. Allocate it once on
	# migration, at a trusted road tile outside all buildable crop footprints.
	# No existing item, crop, stock, clock or actor is edited.
	var complete: Dictionary = Previous.capture(legacy["simulation"],legacy["survival"],legacy["site"],legacy["bases"],legacy["maintenance"],legacy["power"],legacy["agriculture"],legacy["player"])
	if complete.is_empty():
		return {}
	var play: Dictionary = _play_section(complete)
	play["topology"] = Policy.SEED_VERSION
	play["survival"]["supplies"]["containers"].append(Policy.seed_source_row({"seed":Policy.STARTER_SEEDS}))
	var migrated: Dictionary = Previous.restore(complete)
	return migrated if not migrated.is_empty() and migrated["survival"].uses_seed_catalog() else {}

# Storage projection: keep older fixed records byte-compatible. The new
# extension stores all seeds and all contents of the fourth source separately.
# Seed-only base stock rows are represented in that extension, not discarded.
static func split(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA or restore(state).is_empty():
		return {}
	var legacy: Dictionary = state["agriculture_state"].duplicate(true)
	var play: Dictionary = _play_section(legacy)
	play["topology"] = Policy.VERSION
	var supplies: Dictionary = play["survival"]["supplies"]
	var new_source: Dictionary = supplies["containers"].pop_back()["inventory"]["counts"]
	var inventories: Array = [supplies["pack"]]
	for row in supplies["containers"]:
		inventories.append(row["inventory"])
	var amounts: Array = []
	for inventory in inventories:
		var counts: Dictionary = inventory["counts"]
		amounts.append(counts.get("seed",0))
		counts.erase("seed")
	var stocks: Array = _maintenance_section(legacy)["maintenance"]["stocks"]
	var base_seeds: Array = []
	var old_stocks: Array = []
	for row in stocks:
		var counts: Dictionary = row["inventory"]["counts"]
		if counts.has("seed"):
			base_seeds.append({"id":row["id"],"amount":counts["seed"]})
			counts.erase("seed")
		if not counts.is_empty():
			old_stocks.append(row)
	_maintenance_section(legacy)["maintenance"]["stocks"] = old_stocks
	return {"legacy":legacy,"amounts":amounts,"source":new_source,"base_seeds":base_seeds}

static func _valid_seed_amount(value: Variant, allow_zero: bool) -> bool:
	return typeof(value) == TYPE_INT and value >= (0 if allow_zero else 1) and value <= Catalog.definition("seed")["max_quantity"]

# Decode uses validated legacy bytes and explicit integer sections. Rebuild
# actual inventories and validate combined mass/volume instead of validating
# the extension independently of the existing inventory contents.
static func combine(legacy: Dictionary, amounts: Array, source: Dictionary, base_seeds: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or amounts.size() != 4 or base_seeds.size() > Bases.MAX_BASES:
		return {}
	var old: Dictionary = Previous.restore(legacy)
	if old.is_empty() or old["survival"].uses_seed_catalog():
		return {}
	for amount in amounts:
		if not _valid_seed_amount(amount,true):
			return {}
	for item in source:
		if typeof(item) != TYPE_STRING or not Catalog.has_item(item) or item in ["seed_carrot","seed_corn"] or typeof(source[item]) != TYPE_INT or source[item] <= 0 or source[item] > Catalog.definition(item)["max_quantity"]:
			return {}
	var complete: Dictionary = legacy.duplicate(true)
	var play: Dictionary = _play_section(complete)
	play["topology"] = Policy.SEED_VERSION
	var supplies: Dictionary = play["survival"]["supplies"]
	var inventories: Array = [supplies["pack"]]
	for row in supplies["containers"]:
		inventories.append(row["inventory"])
	for i in range(4):
		if amounts[i] > 0:
			inventories[i]["counts"]["seed"] = amounts[i]
	supplies["containers"].append(Policy.seed_source_row(source))
	var by_id: Dictionary = {}
	for row in _maintenance_section(complete)["maintenance"]["stocks"]:
		by_id[row["id"]] = row
	var prior: int = 0
	for seed_row in base_seeds:
		if typeof(seed_row) != TYPE_DICTIONARY or seed_row.size() != 2 or typeof(seed_row.get("id")) != TYPE_INT or not _valid_seed_amount(seed_row.get("amount"),false):
			return {}
		var id: int = seed_row["id"]
		if id <= prior or old["bases"].base_view(id).is_empty():
			return {}
		if not by_id.has(id):
			by_id[id] = {"id":id,"inventory":{"schema":1,"mass_limit_g":Maintenance.STOCK_MASS,"volume_limit_ml":Maintenance.STOCK_VOLUME,"counts":{}}}
		by_id[id]["inventory"]["counts"]["seed"] = seed_row["amount"]
		prior = id
	var ordered: Array = []
	var ids: Array = by_id.keys()
	ids.sort()
	for id in ids:
		ordered.append(by_id[id])
	_maintenance_section(complete)["maintenance"]["stocks"] = ordered
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
