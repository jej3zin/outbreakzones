extends RefCounted
## Schema 6 composes validated schema 5 with the territorial registry.
const Previous = preload("res://shelter/play_checkpoint.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const SCHEMA: int = 6

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, player: Dictionary) -> Dictionary:
	if not bases is Bases or not sim is Simulation or not bases.owns_registry(sim.registry):
		return {}
	var previous: Dictionary = Previous.capture(sim,survival,site,player)
	if previous.is_empty():
		return {}
	var state: Dictionary = {"schema":SCHEMA,"shelter":previous,"territory":bases.snapshot()}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	var legacy: Dictionary
	var territory: Dictionary
	if state["schema"] == Previous.SCHEMA:
		legacy = state
		territory = {"schema":Bases.SCHEMA,"next_id":1,"active_id":0,"bases":[]}
	elif state["schema"] == SCHEMA:
		if state.size() != 3 or typeof(state.get("shelter")) != TYPE_DICTIONARY or typeof(state.get("territory")) != TYPE_DICTIONARY:
			return {}
		legacy = state["shelter"]
		territory = state["territory"]
	else:
		return {}
	var world: Dictionary = Previous.restore(legacy)
	if world.is_empty():
		return {}
	var bases = Bases.new()
	if not bases.configure(world["registry"]) or not bases.restore(territory):
		return {}
	world["bases"] = bases
	return world
