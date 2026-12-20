extends RefCounted
## Schema 16: paid treatment stations and exact pending batch deadlines.
const Previous = preload("res://shelter/water_checkpoint.gd")
const Variety = preload("res://shelter/variety_checkpoint.gd")
const Seed = preload("res://shelter/seed_checkpoint.gd")
const Full = preload("res://shelter/agriculture_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 16

static func _enable(complete: Dictionary,treatments: Array) -> void:
	Seed._play_section(complete)["topology"] = Policy.TREATMENT_VERSION
	complete["agriculture"]["schema"] = Farm.TREATMENT_SCHEMA
	complete["agriculture"]["treatments"] = treatments.duplicate(true)

static func capture(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	if not farm is Farm or farm.has_community_board():
		return {}
	return _capture_payload(sim,survival,site,bases,upkeep,grid,farm,player)

static func _capture_payload(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	if not survival is Session or not survival.uses_treatment_profile():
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
		return world if not world.is_empty() and world["survival"].uses_treatment_profile() else {}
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
	var treatments: Array = complete["agriculture"]["treatments"]
	complete["agriculture"].erase("treatments")
	complete["agriculture"]["schema"] = Farm.WATER_SCHEMA
	Seed._play_section(complete)["topology"] = Policy.WATER_VERSION
	var legacy := {"schema":Previous.SCHEMA,"agriculture_state":complete}
	return {"legacy":legacy,"treatments":treatments} if not Previous.restore(legacy).is_empty() else {}

static func combine(legacy: Dictionary,treatments: Array) -> Dictionary:
	if legacy.get("schema") != Previous.SCHEMA or treatments.size() > Bases.MAX_BASES or Previous.restore(legacy).is_empty():
		return {}
	var complete: Dictionary = legacy["agriculture_state"].duplicate(true)
	_enable(complete,treatments)
	var state := {"schema":SCHEMA,"agriculture_state":complete}
	return state if not restore(state).is_empty() else {}
