extends RefCounted
## Schema 17: preserve the complete schema 16 world and its planting board together.
const Previous = preload("res://shelter/treatment_checkpoint.gd")
const SCHEMA := 17

static func capture(sim: RefCounted,survival: RefCounted,site: RefCounted,bases: RefCounted,upkeep: RefCounted,grid: RefCounted,farm: RefCounted,player: Dictionary) -> Dictionary:
	var payload := Previous._capture_payload(sim,survival,site,bases,upkeep,grid,farm,player)
	if payload.is_empty():
		return {}
	var board: RefCounted = farm.planting_orders()
	if board == null:
		return {}
	var state := {"schema":SCHEMA,"world":payload,"community":board.snapshot()}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or typeof(state.get("community")) != TYPE_DICTIONARY:
		return {}
	if state["world"].get("schema") != Previous.SCHEMA:
		return {}
	var world := Previous.restore(state["world"])
	if world.is_empty():
		return {}
	var board: RefCounted = world["agriculture"].planting_orders()
	if board == null or not board.restore_new(state["community"]):
		return {}
	return world
