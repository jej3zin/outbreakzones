extends RefCounted
## H06c DEV domain: bounded crop plots and deterministic calendar growth.
const PlantingOrders = preload("res://shelter/planting_orders.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")

const SCHEMA: int = 1
const VARIETY_SCHEMA: int = 2
const WATER_SCHEMA: int = 3
const TREATMENT_SCHEMA: int = 4
const TREATMENT_COST: Dictionary = {"wood":1,"stone":1}
const TREATMENT_RAW: int = 2
const TREATMENT_FUEL: Dictionary = {"wood":1}
@warning_ignore("integer_division")
const TREATMENT_TICKS: int = Clock.TICKS_PER_DAY/Climate.SLOTS_PER_DAY
const MAX_TICK: int = (Clock.MAX_DAY_INDEX+1)*Clock.TICKS_PER_DAY-1
const RESERVOIR_CAPACITY: int = 12
const COLLECTOR_COST: Dictionary = {"wood":2,"stone":1,"cloth":1}
const MAX_PLOTS: int = 128
const MAX_PER_BASE: int = 16
const MATURITY: int = 3
const MAX_MOISTURE: int = 4
const DRY_LIMIT: int = 3
# The old recipe is confined to legacy schema fixtures/candidate restoration.
const LEGACY_PLANT_COST: Dictionary = {"food":1,"water":1}
const PLANT_COST: Dictionary = {"seed":1,"water":1}
var _actors: RefCounted
var _orders: RefCounted
var _clock: RefCounted
var _bases: RefCounted
var _upkeep: RefCounted
var _site: RefCounted
var _revision: int = 0
var _last_day: int = -1
var _plots: Dictionary = {}
var _water_profile: bool = false
# Non-potable abstract irrigation units, independent of the inventory.
var _collectors: Dictionary = {}
var _treatment_profile: bool = false
# One paid batch may remain pending per installed station.
var _treatments: Dictionary = {}

func configure(clock: RefCounted, actors: RefCounted, bases: RefCounted, site: RefCounted, upkeep: RefCounted, water_profile: bool = false, treatment_profile: bool = false) -> bool:
	if _clock != null or not clock is Clock or not actors is Registry or not bases is Bases or not site is Placement or not upkeep is Maintenance:
		return false
	if (treatment_profile and not water_profile) or (water_profile and not upkeep.uses_thermal_profile()) or not upkeep.owns_runtime(clock,actors,site) or not upkeep.owns_territory(bases) or not upkeep.synchronized_with_clock():
		return false
	_actors = actors
	_clock = clock
	_bases = bases
	_upkeep = upkeep
	_site = site
	_water_profile = water_profile
	_treatment_profile = treatment_profile
	_last_day = clock.day_index()
	return true

func synchronized_with_clock() -> bool:
	return _clock != null and _clock.day_index() == _last_day and _upkeep.synchronized_with_clock()

func _aligned() -> bool:
	return synchronized_with_clock() and not _clock.is_paused()

func plot_view(cell: Variant) -> Dictionary:
	if typeof(cell) != TYPE_VECTOR3I:
		return {}
	return _plots.get(cell,{}).duplicate(true)

func _plot_count(id: int) -> int:
	var count: int = 0
	for row in _plots.values():
		if row["base_id"] == id:
			count += 1
	return count

func has_community_board() -> bool:
	return _orders != null

# Only schema 17 persists the optional board.
func planting_orders() -> RefCounted:
	if not _treatment_profile:
		return null
	if _orders == null:
		_orders = PlantingOrders.new(self,_actors,_bases)
	return _orders

func _worker_target(id: int, cell: Vector3i) -> bool:
	return not _plots.has(cell) and _upkeep._worker_target(id,cell)

func _commit_order(board: RefCounted, order: Dictionary) -> String:
	if board == null or board != _orders or not _aligned() or not board.is_current(order):
		return "paused"
	var id: int = order["base"]
	var cell: Vector3i = order["cell"]
	var seed_id: String = order["seed"]
	if not _worker_target(id,cell) or Crops.definition(seed_id).is_empty():
		return "invalid"
	if _plots.size() >= MAX_PLOTS or _plot_count(id) >= MAX_PER_BASE:
		return "capacity"
	if not _upkeep._worker_can_plant(id,cell,order["worker"]):
		return "access"
	if not _upkeep._debit(id,{seed_id:1,"water":1}):
		return "materials"
	_record_plant(id,cell,seed_id)
	return "done"

func plant(id: int, cell: Variant, seed_id: Variant = "seed") -> bool:
	if _upkeep == null or Crops.definition(seed_id).is_empty() or (seed_id != "seed" and not _upkeep.uses_crop_varieties()):
		return false
	if not _aligned() or not _upkeep.can_work_crop(id,cell,true) or _plots.has(cell) or _plots.size() >= MAX_PLOTS or _plot_count(id) >= MAX_PER_BASE:
		return false
	if not _upkeep.consume_base_materials(id,{seed_id:1,"water":1} if _upkeep.uses_seed_catalog() else LEGACY_PLANT_COST):
		return false
	return _record_plant(id,cell,seed_id)

func _record_plant(id: int, cell: Vector3i, seed_id: String) -> bool:
	_plots[cell] = {"cell":cell,"base_id":id,"growth":0,"moisture":2,"dry_days":0,"planted_day":_last_day}
	if _upkeep.uses_crop_varieties():
		_plots[cell]["seed_id"] = seed_id
	_revision += 1
	return true

func water(id: int, cell: Variant) -> bool:
	if not _aligned() or not _upkeep.can_work_crop(id,cell,false) or not _plots.has(cell):
		return false
	var row: Dictionary = _plots[cell]
	if row["base_id"] != id or row["moisture"] >= MAX_MOISTURE:
		return false
	# Raw rainwater is never directly credited into the potable inventory.
	if _water_profile and _collectors.has(id) and _collectors[id]["reserve"] > 0:
		_collectors[id]["reserve"] -= 1
	elif not _upkeep.consume_base_materials(id,{"water":1}):
		return false
	row["moisture"] = mini(MAX_MOISTURE,row["moisture"]+2)
	_revision += 1
	return true

func harvest(id: int, cell: Variant) -> bool:
	if not _aligned() or not _upkeep.can_work_crop(id,cell,false) or not _plots.has(cell):
		return false
	var row: Dictionary = _plots[cell]
	var seed_id: String = row.get("seed_id","seed")
	if row["base_id"] != id or row["growth"] != Crops.definition(seed_id)["maturity"]:
		return false
	if not _upkeep._store_crop_harvest(id,cell,seed_id):
		return false
	_plots.erase(cell)
	_revision += 1
	return true

# Only the trusted midnight scheduler can settle the previous complete day,
# after normal base maintenance. Planting day never awards retroactive growth.
func process_day() -> bool:
	if _clock == null or _clock.is_paused() or not _upkeep.synchronized_with_clock() or _clock.day_index() != _last_day+1 or _clock.tick_of_day() != 0:
		return false
	var rain: int = _rain_slots(_last_day)
	var temperature: int = Climate.sample(_last_day,43200,Terrain.SEED)["temperature_c"]
	# Captures only complete days following installation. A passive collector
	# also works while abandoned; automation only serves claimed land.
	for collector in _collectors.values():
		collector["last_used"] = 0
		collector["last_collected"] = 0
		if collector["installed_day"] < _last_day:
			var collected: int = mini(rain,RESERVOIR_CAPACITY-collector["reserve"])
			collector["reserve"] += collected
			collector["last_collected"] = collected
	var cells: Array = _plots.keys()
	if _water_profile:
		cells.sort_custom(_cell_before)
	for cell in cells:
		var row: Dictionary = _plots[cell]
		if not _upkeep.crop_cell_available(cell):
			_plots.erase(cell)
			continue
		if row["planted_day"] == _last_day:
			continue
		var moisture: int = mini(MAX_MOISTURE,row["moisture"]+rain)
		var crop: Dictionary = Crops.definition(row.get("seed_id","seed"))
		if moisture < crop["min_moisture"] and _water_profile:
			var collector: Dictionary = _collectors.get(row["base_id"],{})
			if not collector.is_empty() and collector["installed_day"] < _last_day and collector["enabled"] and collector["reserve"] > 0 and _bases.base_view(row["base_id"])["claimed"]:
				collector["reserve"] -= 1
				collector["last_used"] += 1
				moisture = mini(MAX_MOISTURE,moisture+2)
		if moisture < crop["min_moisture"]:
			row["dry_days"] += 1
			if row["dry_days"] >= crop["dry_limit"]:
				_plots.erase(cell)
			else:
				row["moisture"] = maxi(0,moisture-(2 if temperature >= 25 else 1))
			continue
		row["dry_days"] = 0
		if temperature >= crop["min_temp"] and temperature <= crop["max_temp"]:
			row["growth"] = mini(crop["maturity"],row["growth"]+1)
		row["moisture"] = maxi(0,moisture-(2 if temperature >= 25 else 1))
	for collector in _collectors.values():
		collector["enabled"] = collector["requested"]
	_last_day = _clock.day_index()
	_revision += 1
	return true

static func _rain_slots(day: int) -> int:
	var rain: int = 0
	for slot in range(Climate.SLOTS_PER_DAY):
		if Climate.sample(day,slot*Climate.SLOT_SECONDS,Terrain.SEED)["weather"] == Climate.Weather.RAIN:
			rain += 1
	return rain

func collector_view(id: int) -> Dictionary:
	return _collectors.get(id,{}).duplicate(true)

func install_collector(id: int) -> bool:
	if not _water_profile or not _aligned() or _collectors.has(id) or not _bases.can_access_stock(id):
		return false
	if not _upkeep.consume_base_materials(id,COLLECTOR_COST):
		return false
	_collectors[id] = {"id":id,"installed_day":_last_day,"reserve":0,"requested":false,"enabled":false,"last_collected":0,"last_used":0}
	_revision += 1
	return true

func set_irrigation(id: int,requested: Variant) -> bool:
	if not _water_profile or not _aligned() or typeof(requested) != TYPE_BOOL or not _bases.can_access_stock(id) or not _collectors.has(id) or _collectors[id]["requested"] == requested:
		return false
	_collectors[id]["requested"] = requested
	_revision += 1
	return true

func _now() -> int:
	return _clock.day_index()*Clock.TICKS_PER_DAY+_clock.tick_of_day()

func treatment_view(id: int) -> Dictionary:
	return _treatments.get(id,{}).duplicate(true)

func treatment_status(id: int) -> String:
	var row: Dictionary = treatment_view(id)
	if row.is_empty():
		return "ausente"
	if row["ready_tick"] == -1:
		return "livre"
	return "pronto" if _now() >= row["ready_tick"] else "tratando"

func install_treatment(id: int) -> bool:
	if not _treatment_profile or not _aligned() or not _collectors.has(id) or _treatments.has(id) or not _bases.can_access_stock(id):
		return false
	if not _upkeep.consume_base_materials(id,TREATMENT_COST):
		return false
	_treatments[id] = {"id":id,"installed_tick":_now(),"ready_tick":-1}
	_revision += 1
	return true

# Starting and collecting are explicit player actions. No credit before
# the exact clock deadline and no repeated credit when storage is full.
func operate_treatment(id: int) -> bool:
	if not _treatment_profile or not _aligned() or not _treatments.has(id) or not _collectors.has(id) or not _bases.can_access_stock(id):
		return false
	var row: Dictionary = _treatments[id]
	if row["ready_tick"] != -1:
		if _now() < row["ready_tick"] or not _upkeep._store_treated_water(id):
			return false
		row["ready_tick"] = -1
	else:
		var collector: Dictionary = _collectors[id]
		if _now() > MAX_TICK-TREATMENT_TICKS or collector["reserve"] < TREATMENT_RAW or not _upkeep.consume_base_materials(id,TREATMENT_FUEL):
			return false
		# All checks have passed; same single-threaded authority.
		collector["reserve"] -= TREATMENT_RAW
		row["ready_tick"] = _now()+TREATMENT_TICKS
	_revision += 1
	return true

static func _cell_before(a: Vector3i,b: Vector3i) -> bool:
	if a.z != b.z:
		return a.z < b.z
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x

func snapshot() -> Dictionary:
	if not synchronized_with_clock():
		return {}
	var cells: Array = _plots.keys()
	cells.sort_custom(_cell_before)
	var rows: Array = []
	for cell in cells:
		rows.append(plot_view(cell))
	var result := {"schema":TREATMENT_SCHEMA if _treatment_profile else (WATER_SCHEMA if _water_profile else (VARIETY_SCHEMA if _upkeep.uses_crop_varieties() else SCHEMA)),"day":_last_day,"plots":rows}
	if _water_profile:
		var ids: Array = _collectors.keys()
		ids.sort()
		var collectors: Array = []
		for id in ids:
			collectors.append(collector_view(id))
		result["collectors"] = collectors
	if _treatment_profile:
		var ids: Array = _treatments.keys()
		ids.sort()
		var treatments: Array = []
		for id in ids:
			treatments.append(treatment_view(id))
		result["treatments"] = treatments
	return result

# Independent candidate; no materials debited or refunded during restoration.
func restore(state: Dictionary) -> bool:
	if _clock == null or not _upkeep.synchronized_with_clock() or state.size() != (5 if _treatment_profile else (4 if _water_profile else 3)) or typeof(state.get("schema")) != TYPE_INT or state["schema"] != (TREATMENT_SCHEMA if _treatment_profile else (WATER_SCHEMA if _water_profile else (VARIETY_SCHEMA if _upkeep.uses_crop_varieties() else SCHEMA))) or typeof(state.get("day")) != TYPE_INT or state["day"] != _clock.day_index() or typeof(state.get("plots")) != TYPE_ARRAY:
		return false
	if state["plots"].size() > MAX_PLOTS:
		return false
	var candidate: Dictionary = {}
	var counts: Dictionary = {}
	var previous := Vector3i(0,0,-1)
	for row in state["plots"]:
		if typeof(row) != TYPE_DICTIONARY or row.size() != (7 if _upkeep.uses_crop_varieties() else 6) or typeof(row.get("cell")) != TYPE_VECTOR3I:
			return false
		for key in ["base_id","growth","moisture","dry_days","planted_day"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		var cell: Vector3i = row["cell"]
		var id: int = row["base_id"]
		if id <= 0 or not _cell_before(previous,cell) or _bases.base_at(cell) != id or not _upkeep.crop_cell_available(cell):
			return false
		var crop: Dictionary = Crops.definition(row.get("seed_id") if _upkeep.uses_crop_varieties() else "seed")
		if crop.is_empty():
			return false
		var age: int = state["day"]-row["planted_day"]
		if row["planted_day"] < 0 or age < 0 or row["growth"] < 0 or row["growth"] > mini(crop["maturity"],maxi(0,age-1)):
			return false
		if row["moisture"] < 0 or row["moisture"] > MAX_MOISTURE or row["dry_days"] < 0 or row["dry_days"] >= crop["dry_limit"] or row["growth"]+row["dry_days"] > maxi(0,age-1):
			return false
		if age <= 1 and (row["moisture"] < 2 or row["dry_days"] != 0):
			return false
		counts[id] = counts.get(id,0)+1
		if counts[id] > MAX_PER_BASE:
			return false
		candidate[cell] = row.duplicate(true)
		previous = cell
	var collectors: Dictionary = {}
	if _water_profile:
		if typeof(state.get("collectors")) != TYPE_ARRAY or state["collectors"].size() > Bases.MAX_BASES:
			return false
		var last_id: int = 0
		for row in state["collectors"]:
			if typeof(row) != TYPE_DICTIONARY or row.size() != 7:
				return false
			for field in ["id","installed_day","reserve","last_collected","last_used"]:
				if typeof(row.get(field)) != TYPE_INT:
					return false
			for field in ["requested","enabled"]:
				if typeof(row.get(field)) != TYPE_BOOL:
					return false
			var id: int = row["id"]
			var age: int = state["day"]-row["installed_day"]
			if id <= last_id or _bases.base_view(id).is_empty() or row["installed_day"] < 0 or age < 0:
				return false
			if row["reserve"] < 0 or row["reserve"] > RESERVOIR_CAPACITY or row["last_collected"] < 0 or row["last_collected"] > (_rain_slots(state["day"]-1) if age > 1 else 0) or row["last_used"] < 0 or row["last_used"] > RESERVOIR_CAPACITY:
				return false
			if (age == 0 and row["enabled"]) or (age <= 1 and (row["reserve"] != 0 or row["last_used"] != 0)):
				return false
			collectors[id] = row.duplicate(true)
			last_id = id
	var treatments: Dictionary = {}
	if _treatment_profile:
		if typeof(state.get("treatments")) != TYPE_ARRAY or state["treatments"].size() > Bases.MAX_BASES:
			return false
		var prior: int = 0
		for row in state["treatments"]:
			if typeof(row) != TYPE_DICTIONARY or row.size() != 3:
				return false
			for field in ["id","installed_tick","ready_tick"]:
				if typeof(row.get(field)) != TYPE_INT:
					return false
			var id: int = row["id"]
			var installed: int = row["installed_tick"]
			var ready: int = row["ready_tick"]
			if id <= prior or not collectors.has(id) or installed < collectors[id]["installed_day"]*Clock.TICKS_PER_DAY or installed > _now():
				return false
			if ready != -1 and (ready < installed+TREATMENT_TICKS or ready > MAX_TICK or ready-TREATMENT_TICKS > _now() or ready-TREATMENT_TICKS < (collectors[id]["installed_day"]+2)*Clock.TICKS_PER_DAY):
				return false
			treatments[id] = row.duplicate(true)
			prior = id
	_plots = candidate
	_collectors = collectors
	_treatments = treatments
	_revision += 1
	_last_day = state["day"]
	return true

# Derived presentation revision, intentionally excluded from persistence.
func revision() -> int:
	return _revision

func owns_runtime(clock: RefCounted, upkeep: RefCounted, site: RefCounted) -> bool:
	return _clock != null and _clock == clock and _upkeep == upkeep and _site == site

func owns_territory(bases: RefCounted) -> bool:
	return _bases != null and _bases == bases

func owns_site(site: RefCounted) -> bool:
	return _site != null and _site == site

func has_plot(cell: Variant) -> bool:
	return typeof(cell) == TYPE_VECTOR3I and _plots.has(cell)
