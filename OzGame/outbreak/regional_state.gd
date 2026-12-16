extends RefCounted
## Independent DEV regions; each chunk is a provisional region.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const Infection = preload("res://outbreak/infection_state.gd")
enum Era { CIVILIZATION, INFECTION, COLLAPSE, SURVIVAL, RECONSTRUCTION }
var _registry: RefCounted
var _policy: Array[int] = []
var _regions: Dictionary = {}

func configure(registry: RefCounted, pressure: Variant, service_limit: Variant, order_limit: Variant, recovery: Variant) -> bool:
	if _registry != null or not registry is Registry:
		return false
	for value in [pressure, service_limit, order_limit, recovery]:
		if typeof(value) != TYPE_INT or value < 0 or value > 100:
			return false
	if pressure == 0 or recovery <= maxi(service_limit, order_limit):
		return false
	_registry = registry
	_policy.assign([pressure, service_limit, order_limit, recovery])
	for y in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
		for x in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
			_regions[Vector2i(x, y)] = {"era": Era.CIVILIZATION, "services": 100, "order": 100,
				"healthy": 0, "affected": 0, "transformed": 0, "dead": 0}
	return true

func region(chunk: Vector2i) -> Dictionary:
	var data: Dictionary = _regions.get(chunk, {})
	return data.duplicate()

func set_conditions(chunk: Vector2i, services: Variant, social_order: Variant) -> bool:
	if not _regions.has(chunk) or typeof(services) != TYPE_INT or typeof(social_order) != TYPE_INT:
		return false
	if services < 0 or services > 100 or social_order < 0 or social_order > 100:
		return false
	_regions[chunk]["services"] = services
	_regions[chunk]["order"] = social_order
	return true

func _recount() -> void:
	# Rebuild derived counts, never spawn or move a record. Include inactive entities.
	for chunk in _regions:
		var r: Dictionary = _regions[chunk]
		for key in ["healthy", "affected", "transformed", "dead"]:
			r[key] = 0
	for id in _registry.all_ids():
		var actor: Dictionary = _registry.actor_view(id)
		var r: Dictionary = _regions[actor["chunk"]]
		if actor["state"] == Registry.State.DEAD:
			r["dead"] += 1
		elif actor["state"] == Registry.State.TRANSFORMED:
			r["transformed"] += 1
		elif actor["infection_stage"] == Infection.Stage.HEALTHY:
			r["healthy"] += 1
		else:
			r["affected"] += 1

func refresh() -> bool:
	if _registry == null:
		return false
	_recount()
	for chunk in _regions:
		var r: Dictionary = _regions[chunk]
		var total: int = r["healthy"] + r["affected"] + r["transformed"] + r["dead"]
		if total == 0:
			continue
		match int(r["era"]):
			Era.CIVILIZATION:
				if r["affected"] + r["transformed"] > 0:
					r["era"] = Era.INFECTION
			Era.INFECTION:
				if (r["transformed"] + r["dead"]) * 100 >= total * _policy[0] and r["services"] <= _policy[1]:
					r["era"] = Era.COLLAPSE
			Era.COLLAPSE:
				if r["services"] <= _policy[1] and r["order"] <= _policy[2]:
					r["era"] = Era.SURVIVAL
			Era.SURVIVAL:
				if r["healthy"] > 0 and r["affected"] == 0 and r["transformed"] == 0 and r["services"] >= _policy[3] and r["order"] >= _policy[3]:
					r["era"] = Era.RECONSTRUCTION
	return true

func snapshot() -> Dictionary:
	if _registry == null:
		return {}
	var rows: Array = []
	for y in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
		for x in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
			var chunk := Vector2i(x, y)
			var r: Dictionary = _regions[chunk]
			rows.append({"chunk": chunk, "era": r["era"], "services": r["services"], "order": r["order"]})
	return {"schema": 1, "policy": _policy.duplicate(), "regions": rows}

func restore(data: Dictionary) -> bool:
	if _registry == null or data.size() != 3 or typeof(data.get("schema")) != TYPE_INT or data["schema"] != 1:
		return false
	var policy: Variant = data.get("policy")
	if typeof(policy) != TYPE_ARRAY or policy.size() != _policy.size():
		return false
	for i in range(_policy.size()):
		if typeof(policy[i]) != TYPE_INT or policy[i] != _policy[i]:
			return false
	var rows: Variant = data.get("regions")
	if typeof(rows) != TYPE_ARRAY or rows.size() != _regions.size():
		return false
	var staged: Dictionary = {}
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 4 or typeof(row.get("chunk")) != TYPE_VECTOR2I:
			return false
		var chunk: Vector2i = row["chunk"]
		if not _regions.has(chunk) or staged.has(chunk):
			return false
		for key in ["era", "services", "order"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		if row["era"] < Era.CIVILIZATION or row["era"] > Era.RECONSTRUCTION or row["services"] < 0 or row["services"] > 100 or row["order"] < 0 or row["order"] > 100:
			return false
		staged[chunk] = {"era": row["era"], "services": row["services"], "order": row["order"],
			"healthy": 0, "affected": 0, "transformed": 0, "dead": 0}
	_regions = staged
	_recount()
	return true

func owns_registry(registry: RefCounted) -> bool:
	return _registry != null and _registry == registry
