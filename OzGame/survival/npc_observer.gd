extends RefCounted
## C02c R1 observation only. No movement, inventory, sleep or task mutations.
const Needs = preload("res://survival/npc_needs.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Clock = preload("res://core/world_clock.gd")
var _needs := Needs.new()
var _samples: Dictionary = {}
var _intents: Dictionary = {}
var _last_tick: int = -1

func observe(clock: RefCounted, actors: RefCounted) -> bool:
	if not clock is Clock or not actors is Registry:
		return false
	var now: int = clock.day_index()*Clock.TICKS_PER_DAY + clock.tick_of_day()
	if now < _last_tick:
		return false
	if clock.is_paused() or now == _last_tick:
		return true
	var active: Dictionary = {}
	for id in actors.active_ids():
		active[id] = true
	for id in actors.all_ids():
		var actor: Dictionary = actors.actor_view(id)
		if id == actors.player_id() or actor["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			_needs.remove_actor(id)
			_samples.erase(id)
			_intents.erase(id)
			continue
		var pixel: Vector2i = actor["pixel"]
		var visible: bool = active.has(id)
		var prior: Dictionary = _samples.get(id,{})
		if prior.is_empty():
			if not _needs.register_actor(id,now):
				return false
		else:
			# Only count displacement across consecutive active samples.
			# Region handoffs are not physical walks. Inactive time uses REST
			# metabolism, never sleep/recovery of energy.
			var moved: bool = visible and prior["active"] and prior["pixel"] != pixel and prior["floor"] == actor["floor"]
			var activity: int = P.Activity.WALK if moved else P.Activity.REST
			if not _needs.advance(id,now,activity):
				return false
		_samples[id] = {"pixel":pixel,"floor":actor["floor"],"active":visible}
		var values: Vector4i = _needs.view(id)["values"]
		# Stable temporary caution, matching C02a's identity-derived trait.
		# True personality and resource-aware arbitration are later work.
		var caution := 100 if id%4 == 0 else 0
		var threatened: bool = visible and actor["state"] == Registry.State.FLEE
		_intents[id] = Priority.choose(values,threatened,caution,_intents.get(id,-1),true)
	_last_tick = now
	return true

func view(id: int) -> Dictionary:
	var row: Dictionary = _needs.view(id)
	if not row.is_empty():
		row["intent"] = _intents[id]
	return row

func snapshot() -> Dictionary:
	return _needs.snapshot()
