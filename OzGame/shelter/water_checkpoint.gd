extends RefCounted
## Schema 15: independently conserved non-potable irrigation reservoirs.
const Previous = preload("res://shelter/thermal_checkpoint.gd")
const Variety = preload("res://shelter/variety_checkpoint.gd")
const Seed = preload("res://shelter/seed_checkpoint.gd")
const Full = preload("res://shelter/agriculture_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 15

static func _enable(complete: Dictionary,collectors: Array) -> void:
	Seed._play_section(complete)["topology"] = Policy.WATER_VERSION
	complete["agriculture"]["schema"] = Farm.WATER_SCHEMA
	complete["agriculture"]["collectors"] = collectors.duplicate(true)

static func capture(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_water_profile() or survival.uses_treatment_profile():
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
		return world if not world.is_empty() and world["survival"].uses_water_profile() and not world["survival"].uses_treatment_profile() else {}
	var old: Dictionary = Previous.restore(state)
	if old.is_empty():
		return {}
	var complete: Dictionary = Variety._full(old)
	if complete.is_empty():
		return {}
	_enable(complete,[])
	return restore({"schema":SCHEMA,"agriculture_state":complete})

static func split(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA or restore(state).is_empty():
		return {}
	var complete: Dictionary = state["agriculture_state"].duplicate(true)
	var collectors: Array = complete["agriculture"]["collectors"]
	complete["agriculture"].erase("collectors")
	complete["agriculture"]["schema"] = Farm.VARIETY_SCHEMA
	Seed._play_section(complete)["topology"] = Policy.THERMAL_VERSION
	var legacy := {"schema":Previous.SCHEMA,"agriculture_state":complete}
	return {"legacy":legacy,"collectors":collectors} if not Previous.restore(legacy).is_empty() else {}

static func combine(legacy: Dictionary,collectors: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or collectors.size() > Bases.MAX_BASES or Previous.restore(legacy).is_empty():
		return {}
	var complete: Dictionary = legacy["agriculture_state"].duplicate(true)
	_enable(complete,collectors)
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
