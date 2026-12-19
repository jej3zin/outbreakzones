extends RefCounted
## Schema 10 wraps complete schema 9 and the single attached farm authority.
const Previous = preload("res://shelter/power_checkpoint.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Session = preload("res://survival/session.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const SCHEMA: int = 10

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, grid: RefCounted, farm: RefCounted, player: Dictionary) -> Dictionary:
	if not farm is Farm or not sim is Simulation or not survival is Session:
		return {}
	if not sim.owns_agriculture(farm) or not survival.owns_agriculture(farm) or not farm.owns_runtime(sim.clock,upkeep,site) or not farm.owns_territory(bases):
		return {}
	var previous: Dictionary = Previous.capture(sim,survival,site,bases,upkeep,grid,player)
	var agriculture: Dictionary = farm.snapshot()
	if previous.is_empty() or agriculture.is_empty():
		return {}
	var state := {"schema":SCHEMA,"power_state":previous,"agriculture":agriculture}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	var previous: Dictionary
	if state["schema"] in [5,6,7,8,Previous.SCHEMA]:
		previous = state
	elif state["schema"] == SCHEMA:
		if state.size() != 3 or typeof(state.get("power_state")) != TYPE_DICTIONARY or state["power_state"].get("schema") != Previous.SCHEMA or typeof(state.get("agriculture")) != TYPE_DICTIONARY:
			return {}
		previous = state["power_state"]
	else:
		return {}
	var world: Dictionary = Previous.restore(previous)
	if world.is_empty():
		return {}
	var farm: RefCounted = world["survival"].create_agriculture(world["bases"],world["site"])
	if farm == null:
		return {}
	if state["schema"] == SCHEMA and not farm.restore(state["agriculture"]):
		return {}
	if not world["simulation"].attach_agriculture(farm,world["survival"]):
		return {}
	world["agriculture"] = farm
	return world
