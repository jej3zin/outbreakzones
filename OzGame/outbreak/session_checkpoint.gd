extends RefCounted
## O06.1: in-memory session checkpoint; no disk or scene mutation.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Clock = preload("res://core/world_clock.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Terrain = preload("res://world/terrain.gd")
const WorldStore = preload("res://world/save_store.gd")

static func capture(registry: RefCounted, regions: RefCounted, clock: RefCounted, controller: RefCounted = null, player_view: Dictionary = {}) -> Dictionary:
	if not registry is Registry or not regions is Regions or not clock is Clock:
		return {}
	if not regions.owns_registry(registry) or (registry.player_id() == 0) != player_view.is_empty():
		return {}
	var entities: Dictionary = registry.snapshot()
	var regional: Dictionary = regions.snapshot()
	if entities.is_empty() or regional.is_empty():
		return {}
	var state := {"schema": 1, "registry": entities, "regions": regional, "clock": clock.snapshot(), "paused": clock.is_paused()}
	if controller != null:
		if not controller is Controller or not controller.owns_registry(registry):
			return {}
		var ai: Dictionary = controller.snapshot()
		if ai.is_empty():
			return {}
		state["schema"] = 2
		state["ai"] = ai
	if not player_view.is_empty():
		if state["schema"] != 2 or not _valid_player_view(player_view, registry, clock):
			return {}
		state["schema"] = 3
		state["player"] = player_view.duplicate()
	return state

static func _valid_player_view(view: Dictionary, registry: RefCounted, clock: RefCounted) -> bool:
	if view.size() != 3 or typeof(view.get("id")) != TYPE_INT or view["id"] != 1 or registry.player_id() != 1:
		return false
	if typeof(view.get("position")) != TYPE_VECTOR2 or typeof(view.get("zoom")) != TYPE_INT:
		return false
	var actor: Dictionary = registry.entity(1)
	if actor.is_empty() or (actor["state"] != Registry.State.ROUTINE and actor["state"] != Registry.State.DEAD):
		return false
	if clock.is_paused() != (actor["state"] == Registry.State.DEAD):
		return false
	var position: Vector2 = view["position"]
	var world := {"seed": Terrain.SEED, "clock": clock.snapshot(), "position": position, "zoom": view["zoom"]}
	if actor["floor"] == 1:
		world["floor"] = 1
	if not WorldStore.valid_state(world) or Vector2i(position.round()) != actor["pixel"]:
		return false
	var snapshot: Dictionary = registry.snapshot()
	return snapshot["has_center"] and snapshot["center"] == Terrain.chunk_at(position) and snapshot["center"] == actor["chunk"]

static func restore(data: Dictionary) -> Dictionary:
	# Return a complete fresh session only when all sections validate.
	# Existing caller-owned session is never changed on failure.
	if typeof(data.get("schema")) != TYPE_INT or typeof(data.get("paused")) != TYPE_BOOL:
		return {}
	var schema: int = data["schema"]
	if (schema == 1 and data.size() != 5) or (schema == 2 and (data.size() != 6 or typeof(data.get("ai")) != TYPE_DICTIONARY)) or (schema == 3 and (data.size() != 7 or typeof(data.get("ai")) != TYPE_DICTIONARY or typeof(data.get("player")) != TYPE_DICTIONARY)) or (schema != 1 and schema != 2 and schema != 3):
		return {}
	for key in ["registry", "regions", "clock"]:
		if typeof(data.get(key)) != TYPE_DICTIONARY:
			return {}
	var rs: Dictionary = data["registry"]
	var gs: Dictionary = data["regions"]
	if typeof(rs.get("durations")) != TYPE_ARRAY or typeof(rs.get("combat")) != TYPE_ARRAY:
		return {}
	var registry = Registry.new()
	if not registry.configure(rs["durations"], rs.get("chance"), rs.get("seed")):
		return {}
	var combat: Array = rs["combat"]
	if not combat.is_empty():
		if combat.size() != 4 or not registry.configure_combat(combat[0], combat[1], combat[2], combat[3]):
			return {}
	if not registry.restore(rs):
		return {}
	var policy: Variant = gs.get("policy")
	if typeof(policy) != TYPE_ARRAY or policy.size() != 4:
		return {}
	var regions = Regions.new()
	if not regions.configure(registry, policy[0], policy[1], policy[2], policy[3]) or not regions.restore(gs):
		return {}
	var clock = Clock.new()
	var cs: Dictionary = data["clock"]
	if cs.size() != 3 or typeof(cs.get("schema")) != TYPE_INT or not clock.restore(cs):
		return {}
	clock.set_paused(data["paused"])
	var result := {"registry": registry, "regions": regions, "clock": clock}
	if schema == 3:
		if not registry.bind_player(1, true) or not _valid_player_view(data["player"], registry, clock):
			return {}
		result["player"] = data["player"].duplicate()
	if schema >= 2:
		var ai: Dictionary = data["ai"]
		var ai_policy: Variant = ai.get("policy")
		if typeof(ai_policy) != TYPE_ARRAY or ai_policy.size() != 4:
			return {}
		for value in ai_policy:
			if typeof(value) != TYPE_INT:
				return {}
		var controller = Controller.new()
		if not controller.configure(registry, ai_policy[0], ai_policy[1], ai_policy[2], ai_policy[3]) or not controller.restore(ai):
			return {}
		result["controller"] = controller
	return result
