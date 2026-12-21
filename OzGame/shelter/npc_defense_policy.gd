extends RefCounted
## C02c R5a: local, reactive protection. The registry remains the only
## authority for reach, damage, cooldown, life state and collision.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Physiology = preload("res://survival/physiology.gd")
const Needs = preload("res://survival/npc_needs.gd")
const WOUNDED: int = 50
const MIN_ENERGY: int = Physiology.LIMIT/10

static func living(actor: Dictionary) -> bool:
	return actor.get("state",-1) in [Registry.State.ROUTINE,Registry.State.FLEE]

static func ready(actor: Dictionary, needs: Dictionary) -> bool:
	if not living(actor) or actor["health"] <= WOUNDED or actor["cooldown"] != 0 or needs.is_empty():
		return false
	var v: Vector4i = needs["values"]
	return v.x < Needs.RATION_TRIGGER and v.y < Needs.RATION_TRIGGER and v.z > MIN_ENERGY and v.w > MIN_ENERGY

# Only an enemy already within melee reach of BOTH the protector and at
# least one visible ally qualifies. No pursuit, remote knowledge or ranged damage.
# Wounded first, then lower ally HP, then nearer enemy, then stable IDs.
static func select(actors: RefCounted, protector: int, allies: Array[int], active: Array) -> Dictionary:
	if protector == actors.player_id() or not active.has(protector) or not actors.combat_configured():
		return {}
	var guard: Dictionary = actors.actor_view(protector)
	if not living(guard) or guard["floor"] != 0:
		return {}
	var reach: int = actors.combat_reach()
	var best: Dictionary = {}
	var best_hp: int = Registry.MAX_HEALTH+1
	var best_distance: int = 2147483647
	for enemy in active:
		var target: Dictionary = actors.actor_view(enemy)
		if target.get("state") != Registry.State.TRANSFORMED or not actors.can_sense(guard["pixel"],0,target["pixel"],target["floor"],reach):
			continue
		var dist: int = Vector2i(guard["pixel"]).distance_squared_to(target["pixel"])
		for ally in allies:
			if ally == protector or not active.has(ally):
				continue
			var patient: Dictionary = actors.actor_view(ally)
			if not living(patient) or patient["floor"] != 0:
				continue
			# Require the guard to see the ally as well as the actual danger.
			if not actors.can_sense(guard["pixel"],0,patient["pixel"],0,reach*2) or not actors.can_sense(target["pixel"],target["floor"],patient["pixel"],0,reach):
				continue
			var hp: int = patient["health"]
			if hp < best_hp or (hp == best_hp and (dist < best_distance or (dist == best_distance and (enemy < best.get("enemy",2147483647) or (enemy == best.get("enemy",0) and ally < best.get("ally",2147483647)))))):
				best = {"enemy":enemy,"ally":ally}
				best_hp = hp
				best_distance = dist
	return best
