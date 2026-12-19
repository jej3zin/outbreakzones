extends RefCounted
## Schema 8 preserves schema 7 unchanged and stores the bounded reinforcement set.
const Previous = preload("res://shelter/maintenance_checkpoint.gd")
const Construction = preload("res://shelter/construction.gd")
const SCHEMA: int = 8

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, bases: RefCounted, upkeep: RefCounted, player: Dictionary) -> Dictionary:
	var previous: Dictionary = Previous.capture(sim,survival,site,bases,upkeep,player)
	if previous.is_empty():
		return {}
	var state := {"schema":SCHEMA,"maintenance_state":previous,"reinforced":site.reinforcement_snapshot()}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	var previous: Dictionary
	var reinforced: Array = []
	if state["schema"] in [5,6,Previous.SCHEMA]:
		previous = state
	elif state["schema"] == SCHEMA:
		if state.size() != 3 or typeof(state.get("maintenance_state")) != TYPE_DICTIONARY or state["maintenance_state"].get("schema") != Previous.SCHEMA or typeof(state.get("reinforced")) != TYPE_ARRAY:
			return {}
		previous = state["maintenance_state"]
		reinforced = state["reinforced"]
	else:
		return {}
	if reinforced.size() > Construction.MAX_STRUCTURES:
		return {}
	var world: Dictionary = Previous.restore(previous)
	if world.is_empty():
		return {}
	for cell in reinforced:
		if typeof(cell) != TYPE_VECTOR3I or world["bases"].base_at(cell) == 0:
			return {}
	if not world["site"].restore_reinforcements(reinforced):
		return {}
	return world
