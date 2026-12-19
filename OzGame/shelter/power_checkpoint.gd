extends RefCounted
## Schema 9 wraps complete schema 8 and the single attached power authority.
const Previous = preload("res://shelter/reinforcement_checkpoint.gd")
const Power = preload("res://shelter/base_power.gd")
const Session = preload("res://survival/session.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const SCHEMA: int = 9

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, grid: RefCounted, player: Dictionary) -> Dictionary:
	if not grid is Power or not sim is Simulation or not survival is Session:
		return {}
	if not sim.owns_power(grid) or not survival.owns_power(grid) or not grid.owns_runtime(sim.clock,upkeep) or not grid.owns_territory(bases):
		return {}
	var previous: Dictionary = Previous.capture(sim,survival,site,bases,upkeep,player)
	var energy: Dictionary = grid.snapshot()
	if previous.is_empty() or energy.is_empty():
		return {}
	var state := {"schema":SCHEMA,"reinforcement_state":previous,"power":energy}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	var previous: Dictionary
	if state["schema"] in [5,6,7,Previous.SCHEMA]:
		previous = state
	elif state["schema"] == SCHEMA:
		if state.size() != 3 or typeof(state.get("reinforcement_state")) != TYPE_DICTIONARY or state["reinforcement_state"].get("schema") != Previous.SCHEMA or typeof(state.get("power")) != TYPE_DICTIONARY:
			return {}
		previous = state["reinforcement_state"]
	else:
		return {}
	var world: Dictionary = Previous.restore(previous)
	if world.is_empty():
		return {}
	var grid: RefCounted = world["survival"].create_power(world["bases"])
	if grid == null:
		return {}
	if state["schema"] == SCHEMA and not grid.restore(state["power"]):
		return {}
	if not world["simulation"].attach_power(grid,world["survival"]):
		return {}
	world["power"] = grid
	return world
