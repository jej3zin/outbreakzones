extends RefCounted
## Active-area DEV controller. Authoritative locations and life states remain in Registry.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Clock = preload("res://core/world_clock.gd")

var _registry: RefCounted
var _brains: Dictionary = {}
var _policy: Array[int] = []
var _decisions: Dictionary = {}
var _resolved: bool = true

func configure(registry: RefCounted, vision: int, hearing: int, attack: int, memory: int) -> bool:
	if _registry != null or not registry is Registry:
		return false
	var probe = Brain.new()
	if not probe.configure(vision, hearing, attack, memory):
		return false
	_registry = registry
	_policy.assign([vision, hearing, attack, memory])
	return true

func decision(id: int) -> Dictionary:
	var result: Dictionary = _decisions.get(id, {})
	return result.duplicate(true)

func brain_count() -> int:
	return _brains.size()

func _approach(id: int, pixel: Vector2i, floor: int, target: Vector2i) -> void:
	var best: Vector2i = _registry.best_cardinal_step(pixel, floor, target)
	if best != Vector2i.ZERO:
		_registry.move_infected_step(id, best)

func step(elapsed_ticks: Variant = 1) -> bool:
	# Exactly one decision cycle per positive call, regardless of elapsed ticks.
	# Caller owns scheduling; elapsed ticks age lost-contact memory, not movement distance.
	if _registry == null or typeof(elapsed_ticks) != TYPE_INT or elapsed_ticks <= 0 or elapsed_ticks > Clock.MAX_BATCH:
		return false
	var active: Array = _registry.active_ids()
	var views: Dictionary = {}
	for id in active:
		views[id] = _registry.actor_view(id)
	# Remove terminal records; age inactive brains without simulating their movement.
	for id in _brains.keys():
		var record: Dictionary = _registry.actor_view(id)
		if record.is_empty() or record["state"] != Registry.State.TRANSFORMED:
			_brains.erase(id)
		elif not views.has(id):
			_brains[id].lose_contact()
			_brains[id].advance_ticks(elapsed_ticks)
	_decisions.clear()
	_resolved = false
	for id in active:
		var actor: Dictionary = views[id]
		if actor["state"] != Registry.State.TRANSFORMED:
			continue
		if not _brains.has(id):
			var created = Brain.new()
			created.configure(_policy[0], _policy[1], _policy[2], _policy[3])
			_brains[id] = created
		var brain = _brains[id]
		var origin: Vector2i = actor["pixel"]
		var floor: int = actor["floor"]
		var selected: int = 0
		var best_distance: int = 0
		# Stable ID order; nearest visible living civilian, no through-wall target.
		# All decisions read the same pre-movement view. No sound events fabricated.
		for candidate_id in active:
			var candidate: Dictionary = views[candidate_id]
			if candidate["state"] != Registry.State.ROUTINE and candidate["state"] != Registry.State.FLEE:
				continue
			var target: Vector2i = candidate["pixel"]
			var distance: int = (origin - target).length_squared()
			# A farther or tied candidate cannot beat an already visible target.
			# Stable ascending IDs preserve tie resolution; no geometry change.
			if selected != 0 and distance >= best_distance:
				continue
			if not _registry.can_sense(origin, floor, target, int(candidate["floor"]), _policy[0]):
				continue
			selected = candidate_id
			best_distance = distance
		if selected != 0:
			var target: Dictionary = views[selected]
			brain.observe(origin, floor, target["pixel"], target["floor"], true, false)
		else:
			brain.lose_contact()
			brain.advance_ticks(elapsed_ticks)
		var intent: Dictionary = brain.intent()
		# Structural aggression requires memory of a previously sensed target.
		# No fabricated target, no memory refresh, no attack on open gates.
		var obstacle: Vector3i = Registry.NO_STRUCTURE
		if selected == 0 and intent["state"] == Brain.State.LOST and intent["has_target"] and intent["floor"] == floor:
			obstacle = _registry.structural_target(id,intent["target"])
		if obstacle == Registry.NO_STRUCTURE and intent["has_target"] and intent["floor"] == floor and intent["state"] != Brain.State.ATTACK:
			_approach(id, origin, floor, intent["target"])
		_decisions[id] = {"target_id": selected, "intent": intent}
		if obstacle != Registry.NO_STRUCTURE:
			_decisions[id]["structure"] = obstacle
	return true

func resolve_attacks() -> Array[int]:
	# Explicit second phase after decisions. One resolution per decision cycle.
	# Registry checks the CURRENT target, floor, life state, range and cooldown.
	var accepted: Array[int] = []
	if _registry == null or _resolved:
		return accepted
	_resolved = true
	if not _registry.combat_configured():
		return accepted
	var ids: Array = _decisions.keys()
	ids.sort()
	for id in ids:
		var d: Dictionary = _decisions[id]
		if d["target_id"] != 0 and d["intent"]["state"] == Brain.State.ATTACK:
			if _registry.attack(int(id), int(d["target_id"])):
				accepted.append(int(id))
		elif d.has("structure") and d["target_id"] == 0 and d["intent"]["state"] == Brain.State.LOST:
			# Keep the legacy accepted list restricted to actor hits.
			_registry.attack_structure(int(id),d["structure"],d["intent"]["target"])
	return accepted

func owns_registry(registry: RefCounted) -> bool:
	return _registry != null and _registry == registry

func snapshot() -> Dictionary:
	# Checkpoints are permitted only at a completed decision boundary.
	# Decisions are ephemeral; never replay an attack after restoring.
	if _registry == null or not _resolved:
		return {}
	var rows: Array = []
	var ids: Array = _brains.keys()
	ids.sort()
	for id in ids:
		var actor: Dictionary = _registry.actor_view(id)
		if actor.is_empty() or actor["state"] != Registry.State.TRANSFORMED:
			continue
		rows.append({"id": id, "intent": _brains[id].intent()})
	return {"schema": 1, "policy": _policy.duplicate(), "brains": rows}

func restore(data: Dictionary) -> bool:
	if _registry == null or not _resolved or data.size() != 3 or typeof(data.get("schema")) != TYPE_INT or data["schema"] != 1:
		return false
	var policy: Variant = data.get("policy")
	if typeof(policy) != TYPE_ARRAY or policy.size() != 4:
		return false
	for i in range(4):
		if typeof(policy[i]) != TYPE_INT or policy[i] != _policy[i]:
			return false
	var rows: Variant = data.get("brains")
	if typeof(rows) != TYPE_ARRAY or rows.size() > Registry.MAX_ENTITIES:
		return false
	var staged: Dictionary = {}
	var last_id: int = 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("id")) != TYPE_INT or typeof(row.get("intent")) != TYPE_DICTIONARY:
			return false
		var id: int = row["id"]
		if id <= last_id:
			return false
		var actor: Dictionary = _registry.actor_view(id)
		if actor.is_empty() or actor["state"] != Registry.State.TRANSFORMED:
			return false
		var created = Brain.new()
		if not created.configure(_policy[0], _policy[1], _policy[2], _policy[3]) or not created.restore_intent(row["intent"]):
			return false
		if row["intent"]["has_target"] and row["intent"]["floor"] != actor["floor"]:
			return false
		staged[id] = created
		last_id = id
	_brains = staged
	_decisions.clear()
	return true
