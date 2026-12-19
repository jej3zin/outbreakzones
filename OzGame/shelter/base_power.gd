extends RefCounted
## H06a DEV: bounded local energy grid; isolated from scene and disk for now.
const Clock = preload("res://core/world_clock.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")

const SCHEMA: int = 1
const THERMAL_SCHEMA: int = 2
enum Device { SOLAR = 1, BATTERY = 2, LAMP = 4, FRIDGE = 8 }
const DEVICE_MASK: int = 7
const THERMAL_MASK: int = 15
@warning_ignore("integer_division")
const SLOT_TICKS: int = Clock.TICKS_PER_DAY/Climate.SLOTS_PER_DAY
# Abstract gameplay units, not watts, physical quantities or final balance.
const BATTERY_CAPACITY: int = 24
const LAMP_DEMAND: int = 4
const FRIDGE_DEMAND: int = 3
const RECIPES: Dictionary = {
	Device.SOLAR: {"scrap":3},
	Device.BATTERY: {"scrap":2},
	Device.LAMP: {"wood":1,"scrap":1},
	# Abstract insulated compartment recipe; no claim of real fabrication.
	Device.FRIDGE: {"wood":2,"stone":2,"cloth":1}
}
var _clock: RefCounted
var _bases: RefCounted
var _upkeep: RefCounted
var _last_slot: int = -1
var _grids: Dictionary = {}

func configure(clock: RefCounted, bases: RefCounted, upkeep: RefCounted) -> bool:
	if _clock != null or not clock is Clock or not bases is Bases or not upkeep is Maintenance:
		return false
	if not upkeep.owns_power_scope(clock,bases) or not upkeep.synchronized_with_clock():
		return false
	_clock = clock
	_bases = bases
	_upkeep = upkeep
	_last_slot = _slot()
	return true

func _slot() -> int:
	return Climate.slot_at(_clock.day_index(),_clock.second_of_day())

func _aligned() -> bool:
	return _clock != null and not _clock.is_paused() and _upkeep.synchronized_with_clock() and _slot() == _last_slot

func _empty_grid(id: int) -> Dictionary:
	var row := {"id":id,"installed":0,"active":0,"requested":false,"enabled":false,"charge":0,"generated":0,"served":false}
	if _upkeep.uses_thermal_profile():
		row["cold_requested"] = false
		row["cold_enabled"] = false
		row["cold_served"] = false
	return row

func grid_view(id: int) -> Dictionary:
	if _clock == null or _bases.base_view(id).is_empty():
		return {}
	return _grids.get(id,_empty_grid(id)).duplicate(true)

static func recipe(device: int) -> Dictionary:
	return RECIPES.get(device,{}).duplicate()

func install(id: int, device: Variant) -> bool:
	if not _aligned() or typeof(device) != TYPE_INT or not RECIPES.has(device) or (device == Device.FRIDGE and not _upkeep.uses_thermal_profile()) or not _bases.can_access_stock(id):
		return false
	var row: Dictionary = grid_view(id)
	if (row["installed"] & int(device)) != 0:
		return false
	if not _upkeep.consume_base_materials(id,recipe(device)):
		return false
	# Deferred to next slot boundary; never generate from a partial interval.
	row["installed"] |= int(device)
	_grids[id] = row
	return true

func set_lamp(id: int, requested: Variant) -> bool:
	if not _aligned() or typeof(requested) != TYPE_BOOL or not _bases.can_access_stock(id) or not _grids.has(id):
		return false
	var row: Dictionary = _grids[id]
	if (row["installed"] & Device.LAMP) == 0 or row["requested"] == requested:
		return false
	row["requested"] = requested
	return true

func set_fridge(id: int,requested: Variant) -> bool:
	if not _aligned() or not _upkeep.uses_thermal_profile() or typeof(requested) != TYPE_BOOL or not _bases.can_access_stock(id) or not _grids.has(id):
		return false
	var row: Dictionary = _grids[id]
	if (row["installed"] & Device.FRIDGE) == 0 or row["cold_requested"] == requested:
		return false
	row["cold_requested"] = requested
	return true

static func generation_for_slot(slot: int) -> int:
	if slot < 0 or slot >= (Clock.MAX_DAY_INDEX+1)*Climate.SLOTS_PER_DAY:
		return 0
	var phase: int = posmod(slot,Climate.SLOTS_PER_DAY)
	# DEV daylight production interval: 08:00–20:00, climate sampled from
	# the same deterministic world model. No production at night.
	if phase not in [2,3,4]:
		return 0
	@warning_ignore("integer_division")
	var day: int = slot/Climate.SLOTS_PER_DAY
	var weather: int = Climate.sample(day,phase*Climate.SLOT_SECONDS,Terrain.SEED)["weather"]
	match weather:
		Climate.Weather.CLEAR: return 12
		Climate.Weather.CLOUDY: return 6
		_: return 3

# Trusted scheduler must call after the single world-clock advance, and after
# daily upkeep at midnight. Settles the PREVIOUS complete interval once.
# Commands change the following full interval, avoiding retroactive output.
func process_slot() -> bool:
	if _clock == null or _clock.is_paused() or not _upkeep.synchronized_with_clock() or _slot() != _last_slot+1 or _clock.tick_of_day()%SLOT_TICKS != 0:
		return false
	var sunlight: int = generation_for_slot(_last_slot)
	var thermal: bool = _upkeep.uses_thermal_profile()
	var cold_bases: Dictionary = {}
	for id in _grids:
		var row: Dictionary = _grids[id]
		var active: int = row["active"]
		var generation: int = sunlight if (active & Device.SOLAR) != 0 else 0
		var available: int = row["charge"]+generation
		if thermal:
			# Cold storage takes priority over lighting. Charge is spent only
			# for a fully served interval; no retroactive device activation.
			var cold: bool = (active & Device.FRIDGE) != 0 and row["cold_enabled"] and available >= FRIDGE_DEMAND
			if cold:
				available -= FRIDGE_DEMAND
				cold_bases[id] = true
			row["cold_served"] = cold
			row["cold_enabled"] = row["cold_requested"]
		var served: bool = (active & Device.LAMP) != 0 and row["enabled"] and available >= LAMP_DEMAND
		if served:
			available -= LAMP_DEMAND
		row["charge"] = mini(available,BATTERY_CAPACITY) if (active & Device.BATTERY) != 0 else 0
		row["generated"] = generation
		row["served"] = served
		row["active"] = row["installed"]
		row["enabled"] = row["requested"]
	if thermal:
		_upkeep._settle_thermal_slot(cold_bases)
	_last_slot = _slot()
	return true

func snapshot() -> Dictionary:
	if _clock == null or _slot() != _last_slot:
		return {}
	var rows: Array = []
	var ids: Array = _grids.keys()
	ids.sort()
	for id in ids:
		rows.append(grid_view(id))
	return {"schema":THERMAL_SCHEMA if _upkeep.uses_thermal_profile() else SCHEMA,"slot":_last_slot,"grids":rows}

# Independent candidate; stock/material conservation is in the already
# validated maintenance checkpoint. Never seed or refund resources here.
func restore(state: Dictionary) -> bool:
	if _clock == null or not _upkeep.synchronized_with_clock() or state.size() != 3 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != (THERMAL_SCHEMA if _upkeep.uses_thermal_profile() else SCHEMA) or typeof(state.get("slot")) != TYPE_INT or state["slot"] != _slot() or typeof(state.get("grids")) != TYPE_ARRAY:
		return false
	var rows: Array = state["grids"]
	if rows.size() > Bases.MAX_BASES:
		return false
	var candidate: Dictionary = {}
	var thermal: bool = _upkeep.uses_thermal_profile()
	var previous: int = 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != (11 if thermal else 8):
			return false
		for key in ["id","installed","active","charge","generated"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		for key in ["requested","enabled","served"]:
			if typeof(row.get(key)) != TYPE_BOOL:
				return false
		var id: int = row["id"]
		var installed: int = row["installed"]
		var active: int = row["active"]
		if id <= previous or _bases.base_view(id).is_empty() or installed <= 0 or installed > (THERMAL_MASK if thermal else DEVICE_MASK) or active < 0 or (active & installed) != active:
			return false
		if row["requested"] and (installed & Device.LAMP) == 0 or row["enabled"] and (active & Device.LAMP) == 0 or row["served"] and (active & Device.LAMP) == 0:
			return false
		if thermal:
			for key in ["cold_requested","cold_enabled","cold_served"]:
				if typeof(row.get(key)) != TYPE_BOOL:
					return false
			if row["cold_requested"] and (installed & Device.FRIDGE) == 0 or (row["cold_enabled"] or row["cold_served"]) and (active & Device.FRIDGE) == 0:
				return false
			if _slot() == 0 and row["cold_served"]:
				return false
		if row["charge"] < 0 or row["charge"] > BATTERY_CAPACITY or (row["charge"] > 0 and (active & Device.BATTERY) == 0):
			return false
		if _slot() == 0 and (active != 0 or row["generated"] != 0 or row["served"]):
			return false
		if row["generated"] != 0 and ((active & Device.SOLAR) == 0 or row["generated"] != generation_for_slot(_slot()-1)):
			return false
		candidate[id] = row.duplicate(true)
		previous = id
	_grids = candidate
	_last_slot = _slot()
	return true

# Identity/synchronization checks for one live runtime and composite save.
func owns_runtime(clock: RefCounted, upkeep: RefCounted) -> bool:
	return _clock != null and _clock == clock and _upkeep == upkeep

func owns_territory(bases: RefCounted) -> bool:
	return _bases != null and _bases == bases

func synchronized_with_clock() -> bool:
	return _clock != null and _slot() == _last_slot
