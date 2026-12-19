extends RefCounted
## Schema 7 wraps schema 6 and the single maintenance authority.
const Previous = preload("res://shelter/base_checkpoint.gd")
const Legacy = preload("res://shelter/play_checkpoint.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const SCHEMA: int = 7

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, player: Dictionary) -> Dictionary:
	if not upkeep is Maintenance or not sim is Simulation or not survival is Session:
		return {}
	if not sim.owns_maintenance(upkeep) or not survival.owns_maintenance(upkeep) or not upkeep.owns_runtime(sim.clock,sim.registry,site) or not upkeep.owns_territory(bases):
		return {}
	var previous: Dictionary = Previous.capture(sim,survival,site,bases,player)
	var stock: Dictionary = upkeep.snapshot()
	if previous.is_empty() or stock.is_empty():
		return {}
	var state := {"schema":SCHEMA,"bases":previous,"maintenance":stock}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	var previous: Dictionary
	if state["schema"] in [Previous.SCHEMA,Legacy.SCHEMA]:
		previous = state
	elif state["schema"] == SCHEMA:
		if state.size() != 3 or typeof(state.get("bases")) != TYPE_DICTIONARY or typeof(state.get("maintenance")) != TYPE_DICTIONARY or state["bases"].get("schema") != Previous.SCHEMA:
			return {}
		previous = state["bases"]
	else:
		return {}
	var world: Dictionary = Previous.restore(previous)
	if world.is_empty():
		return {}
	var upkeep: RefCounted = world["survival"].create_maintenance(world["bases"],world["site"])
	if upkeep == null:
		return {}
	if state["schema"] == SCHEMA and not upkeep.restore(state["maintenance"]):
		return {}
	if not world["simulation"].attach_maintenance(upkeep,world["survival"]):
		return {}
	world["maintenance"] = upkeep
	return world
