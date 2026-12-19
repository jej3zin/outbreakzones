extends RefCounted
## H06c DEV domain: bounded crop plots and deterministic calendar growth.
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
const MAX_PLOTS: int = 128
const MAX_PER_BASE: int = 16
const MATURITY: int = 3
const MAX_MOISTURE: int = 4
const DRY_LIMIT: int = 3
# The old recipe is confined to legacy schema fixtures/candidate restoration.
const LEGACY_PLANT_COST: Dictionary = {"food":1,"water":1}
const PLANT_COST: Dictionary = {"seed":1,"water":1}
var _clock: RefCounted
var _bases: RefCounted
var _upkeep: RefCounted
var _site: RefCounted
var _revision: int = 0
var _last_day: int = -1
var _plots: Dictionary = {}

func configure(clock: RefCounted, actors: RefCounted, bases: RefCounted, site: RefCounted, upkeep: RefCounted) -> bool:
	if _clock != null or not clock is Clock or not actors is Registry or not bases is Bases or not site is Placement or not upkeep is Maintenance:
		return false
	if not upkeep.owns_runtime(clock,actors,site) or not upkeep.owns_territory(bases) or not upkeep.synchronized_with_clock():
		return false
	_clock = clock
	_bases = bases
	_upkeep = upkeep
	_site = site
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

func plant(id: int, cell: Variant, seed_id: Variant = "seed") -> bool:
	if _upkeep == null or Crops.definition(seed_id).is_empty() or (seed_id != "seed" and not _upkeep.uses_crop_varieties()):
		return false
	if not _aligned() or not _upkeep.can_work_crop(id,cell,true) or _plots.has(cell) or _plots.size() >= MAX_PLOTS or _plot_count(id) >= MAX_PER_BASE:
		return false
	if not _upkeep.consume_base_materials(id,{seed_id:1,"water":1} if _upkeep.uses_seed_catalog() else LEGACY_PLANT_COST):
		return false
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
	if not _upkeep.consume_base_materials(id,{"water":1}):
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
	var rain: int = 0
	for slot in range(Climate.SLOTS_PER_DAY):
		if Climate.sample(_last_day,slot*Climate.SLOT_SECONDS,Terrain.SEED)["weather"] == Climate.Weather.RAIN:
			rain += 1
	var temperature: int = Climate.sample(_last_day,43200,Terrain.SEED)["temperature_c"]
	for cell in _plots.keys():
		var row: Dictionary = _plots[cell]
		if not _upkeep.crop_cell_available(cell):
			_plots.erase(cell)
			continue
		if row["planted_day"] == _last_day:
			continue
		var moisture: int = mini(MAX_MOISTURE,row["moisture"]+rain)
		var crop: Dictionary = Crops.definition(row.get("seed_id","seed"))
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
	_last_day = _clock.day_index()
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
	return {"schema":VARIETY_SCHEMA if _upkeep.uses_crop_varieties() else SCHEMA,"day":_last_day,"plots":rows}

# Independent candidate; no materials debited or refunded during restoration.
func restore(state: Dictionary) -> bool:
	if _clock == null or not _upkeep.synchronized_with_clock() or state.size() != 3 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != (VARIETY_SCHEMA if _upkeep.uses_crop_varieties() else SCHEMA) or typeof(state.get("day")) != TYPE_INT or state["day"] != _clock.day_index() or typeof(state.get("plots")) != TYPE_ARRAY:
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
	_plots = candidate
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
