extends RefCounted
## H05c1: stock conservation and deterministic upkeep; no scene or disk activation.
const Foods = preload("res://survival/food_catalog.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Construction = preload("res://shelter/construction.gd")
const Inventory = preload("res://survival/inventory.gd")
const Containers = preload("res://survival/container_registry.gd")

# Provisional DEV policy, not final difficulty or simulated NPC labor.
const SCHEMA: int = 1
const STOCK_MASS: int = 75000
const STOCK_VOLUME: int = 100000
const ABANDONED_WEAR: int = 5
var _clock: RefCounted
var _actors: RefCounted
var _bases: RefCounted
var _site: RefCounted
var _supplies: RefCounted
var _stocks: Dictionary = {}
var _last_day: int = -1
var _seed_catalog: bool = false
var _varieties: bool = false

func configure(clock: RefCounted, actors: RefCounted, bases: RefCounted, site: RefCounted, supplies: RefCounted, seed_catalog: bool = false, varieties: bool = false) -> bool:
	if (varieties and not seed_catalog) or _clock != null or not clock is Clock or not actors is Registry or not bases is Bases or not site is Placement or not supplies is Containers:
		return false
	if not bases.owns_registry(actors) or not site.owns_registry(actors) or not supplies.owns_registry(actors) or (supplies.uses_food_profile() and not varieties):
		return false
	_clock = clock
	_actors = actors
	_bases = bases
	_site = site
	_supplies = supplies
	_seed_catalog = seed_catalog
	_varieties = varieties
	_last_day = clock.day_index()
	return true

func _new_stock() -> RefCounted:
	var stock = Inventory.new()
	stock.configure(STOCK_MASS,STOCK_VOLUME,_supplies.uses_food_profile(),_supplies.uses_thermal_profile(),_supplies.uses_thermal_profile())
	return stock

func _aligned() -> bool:
	return _clock != null and not _clock.is_paused() and _clock.day_index() == _last_day

func stock_view(id: int) -> Dictionary:
	if _clock == null or _bases.base_view(id).is_empty():
		return {}
	if _stocks.has(id):
		return _stocks[id].snapshot()
	return _new_stock().snapshot()

func transfer(id: int, item: String, amount: Variant, deposit_to_base: Variant) -> bool:
	if not Crops.supports_item(item,_seed_catalog,_varieties) or not _aligned() or typeof(deposit_to_base) != TYPE_BOOL or not _bases.can_access_stock(id):
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		if not deposit_to_base:
			return false
		stock = _new_stock()
	if not _supplies.transfer_base_stock(_actors.player_id(),stock,item,amount,deposit_to_base):
		return false
	if stock.snapshot()["counts"].is_empty():
		_stocks.erase(id)
	else:
		_stocks[id] = stock
	return true

# Trusted day-boundary caller must use this INSTEAD of ordinary wear_days.
# Apply regular wear to unclaimed/claimed land, accelerated wear to abandoned
# claims. Repair only surviving claimed structures with >= one repair unit lost.
# Stable cell order is required when the stock cannot repair every structure.
func process_day() -> bool:
	if _clock == null or _clock.is_paused() or _clock.day_index() != _last_day+1:
		return false
	if _supplies.uses_food_profile() and not _supplies.uses_thermal_profile():
		for id in _stocks.keys():
			_stocks[id]._settle_food_day()
			if _stocks[id].snapshot()["counts"].is_empty():
				_stocks.erase(id)
	var cells: Array = _site.snapshot().keys()
	cells.sort_custom(func(a: Vector3i,b: Vector3i) -> bool:
		if a.z != b.z:
			return a.z < b.z
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x)
	for cell in cells:
		var id: int = _bases.base_at(cell)
		var base: Dictionary = _bases.base_view(id)
		var claimed: bool = not base.is_empty() and base["claimed"]
		var wear: int = ABANDONED_WEAR if not base.is_empty() and not claimed else Construction.DAILY_WEAR
		_site.wear_structure(cell,wear)
		if not claimed or not _stocks.has(id):
			continue
		var row: Dictionary = _site.structure_view(cell)
		if row.is_empty() or Construction.MAX_HP[row["kind"]]-row["hp"] < Construction.REPAIR_HP:
			continue
		var stock: RefCounted = _stocks[id]
		if _site.maintain_structure(stock,cell) and stock.snapshot()["counts"].is_empty():
			_stocks.erase(id)
	_last_day = _clock.day_index()
	return true

func snapshot() -> Dictionary:
	if _clock == null or _clock.day_index() != _last_day:
		return {}
	var rows: Array = []
	var ids: Array = _stocks.keys()
	ids.sort()
	for id in ids:
		rows.append({"id":id,"inventory":_stocks[id].snapshot()})
	return {"schema":SCHEMA,"day":_last_day,"stocks":rows}

# Stage all stock inventories against restored territorial identities and clock.
# Empty legacy state is supplied by the future composite checkpoint migration.
func restore(state: Dictionary) -> bool:
	if _clock == null or state.size() != 3 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA:
		return false
	if typeof(state.get("day")) != TYPE_INT or state["day"] != _clock.day_index() or typeof(state.get("stocks")) != TYPE_ARRAY:
		return false
	var rows: Array = state["stocks"]
	if rows.size() > Bases.MAX_BASES:
		return false
	var candidate: Dictionary = {}
	var previous: int = 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("id")) != TYPE_INT or typeof(row.get("inventory")) != TYPE_DICTIONARY:
			return false
		var id: int = row["id"]
		if id <= previous or _bases.base_view(id).is_empty():
			return false
		var stock = _new_stock()
		if not stock.restore(row["inventory"]) or stock.snapshot()["counts"].is_empty():
			return false
		for item in stock.snapshot()["counts"]:
			if not Crops.supports_item(item,_seed_catalog,_varieties):
				return false
		candidate[id] = stock
		previous = id
	_stocks = candidate
	_last_day = state["day"]
	return true

# Identity checks for the one live scheduler and composite checkpoint.
func owns_runtime(clock: RefCounted, actors: RefCounted, site: RefCounted) -> bool:
	return _clock != null and _clock == clock and _actors == actors and _site == site

func owns_territory(bases: RefCounted) -> bool:
	return _bases != null and _bases == bases

func synchronized_with_clock() -> bool:
	return _clock != null and _clock.day_index() == _last_day

# Internal infrastructure transaction: costs are positive quantities from a
# trusted recipe, never player-supplied credits. Same bounded base stock.
func consume_base_materials(id: int, costs: Dictionary) -> bool:
	return _aligned() and _bases.can_access_stock(id) and _debit(id,costs)

func _worker_target(id: int, cell: Vector3i) -> bool:
	return synchronized_with_clock() and _bases.base_at(cell) == id and _site.crop_cell_available(_supplies,cell) and not _site.crop_occupied(cell)

func _worker_can_plant(id: int, cell: Vector3i, worker: int) -> bool:
	return _worker_target(id,cell) and _bases.worker_inside(id,worker) and worker in _actors.active_ids() and _site._can_place_as(_supplies,cell,worker)

func _debit(id: int, costs: Dictionary) -> bool:
	if not _stocks.has(id) or costs.is_empty():
		return false
	var delta: Dictionary = {}
	for item in costs:
		if typeof(item) != TYPE_STRING or not Crops.supports_item(item,_seed_catalog,_varieties) or typeof(costs[item]) != TYPE_INT or costs[item] <= 0 or costs[item] > Inventory.MAX_DELTA:
			return false
		delta[item] = -int(costs[item])
	var stock: RefCounted = _stocks[id]
	if not stock.apply(delta):
		return false
	if stock.snapshot()["counts"].is_empty():
		_stocks.erase(id)
	return true

func owns_power_scope(clock: RefCounted, bases: RefCounted) -> bool:
	return _clock != null and _clock == clock and _bases == bases

# Internal agriculture adapter. The live command layer must never expose
# the production credit directly; only a validated mature plot can call it.
const CROP_HARVEST_FOOD: int = 3
const CROP_HARVEST_SEEDS: int = 2

func crop_cell_available(cell: Variant) -> bool:
	return _clock != null and _site.crop_cell_available(_supplies,cell)

func can_work_crop(id: int, cell: Variant, planting: bool) -> bool:
	return _aligned() and typeof(cell) == TYPE_VECTOR3I and _bases.base_at(cell) == id and _bases.can_access_stock(id) and _site.can_tend_crop(_supplies,cell,planting)

func _store_crop_harvest(id: int, cell: Vector3i, seed_id: String = "seed") -> bool:
	var crop: Dictionary = Crops.definition(seed_id)
	if crop.is_empty() or (seed_id != "seed" and not _varieties) or not can_work_crop(id,cell,false):
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		stock = _new_stock()
	var food_id: String = "food"
	if _supplies.uses_food_profile():
		food_id = "food_fresh"
		if seed_id == "seed_carrot":
			food_id = "food_carrot"
		elif seed_id == "seed_corn":
			food_id = "food_corn"
	var yield_items: Dictionary = {food_id:crop["food"]}
	if _seed_catalog:
		yield_items[seed_id] = crop["seeds"]
	if not stock.apply(yield_items):
		return false
	_stocks[id] = stock
	return true

func uses_seed_catalog() -> bool:
	return _seed_catalog

func uses_crop_varieties() -> bool:
	return _varieties

# Fictional DEV preservation recipe: consume two fresh portions and one
# wood, create a single preserved portion in the same transaction.
func preserve_food(id: int,item: String) -> bool:
	if not _aligned() or not _supplies.uses_food_profile() or item not in Foods.FRESH or not _bases.can_access_stock(id) or not _stocks.has(id):
		return false
	return _stocks[id].apply({item:-2,"wood":-1,"food_dried":1})

func uses_thermal_profile() -> bool:
	return _supplies != null and _supplies.uses_thermal_profile()

# Called once by the authoritative slot solver, after real power allocation.
# Even food in unpowered and abandoned bases ages normally.
func _settle_thermal_slot(cold_bases: Dictionary) -> void:
	if not uses_thermal_profile():
		return
	for id in _stocks.keys():
		_stocks[id]._settle_food_slot(cold_bases.has(id))
		if _stocks[id].snapshot()["counts"].is_empty():
			_stocks.erase(id)

# Trusted completed-treatment adapter. The farm retains the pending batch
# until this bounded local inventory transaction succeeds.
func _store_treated_water(id: int) -> bool:
	if not _aligned() or not uses_thermal_profile() or not _bases.can_access_stock(id):
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		stock = _new_stock()
	if not stock.apply({"water":1}):
		return false
	_stocks[id] = stock
	return true

## Trusted NPC scheduler only: one real ration from the claimed base the
## worker physically occupies. The simulation verifies membership and orders.
func consume_worker_ration(base: int,worker: int,item: String) -> bool:
	if item != "water" and not Foods.RELIEF.has(item):
		return false
	if not _aligned() or not _bases.worker_inside(base,worker) or worker not in _actors.active_ids():
		return false
	return _debit(base,{item:1})
