extends RefCounted
## Derived connected groups of active transformed actors. No entity ownership.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Sense = preload("res://outbreak/infected_perception.gd")

static func groups(registry: RefCounted, radius: int, minimum: int) -> Array:
	var result: Array = []
	if not registry is Registry or radius <= 0 or radius > Sense.MAX_RANGE or minimum < 2 or minimum > Registry.MAX_ACTIVE:
		return result
	var ids: Array[int] = []
	var views: Dictionary = {}
	for id in registry.active_ids():
		var actor: Dictionary = registry.actor_view(id)
		if actor["state"] == Registry.State.TRANSFORMED:
			ids.append(int(id))
			views[id] = actor
	ids.sort()
	var visited: Dictionary = {}
	for root in ids:
		if visited.has(root):
			continue
		var members: Array[int] = [root]
		visited[root] = true
		var cursor: int = 0
		while cursor < members.size():
			var current: int = members[cursor]
			cursor += 1
			var a: Dictionary = views[current]
			for other in ids:
				if visited.has(other):
					continue
				var b: Dictionary = views[other]
				if Sense.can_sense(a["pixel"], a["floor"], b["pixel"], b["floor"], radius):
					visited[other] = true
					members.append(other)
		if members.size() >= minimum:
			members.sort()
			result.append({"group_id": members[0], "floor": views[root]["floor"], "members": members})
	return result
