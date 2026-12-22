extends RefCounted
## C02c: bounded observation; local rations are a separate paid transaction.
const Needs = preload("res://survival/npc_needs.gd")
const P = preload("res://survival/physiology.gd")
const Priority = preload("res://survival/npc_priority.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
const Clock = preload("res://core/world_clock.gd")
var _needs := Needs.new()
var _samples: Dictionary = {}
var _intents: Dictionary = {}
var _last_tick: int = -1

func observe(clock: RefCounted, actors: RefCounted, sleeping: Dictionary = {},coarse_member: Callable = Callable(),personality: Callable = Callable()) -> bool:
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
			# A bounded step settled by the independent community scheduler is
			# also real walking. The saved previous sample makes this resumable.
			if not visible and not prior["active"] and prior["floor"] == actor["floor"] and coarse_member.is_valid():
				var delta: Vector2i = pixel-prior["pixel"]
				if delta != Vector2i.ZERO and absi(delta.x)+absi(delta.y) <= Movement.MAX_STEP and Terrain.chunk_at(Vector2(prior["pixel"])) == actor["chunk"] and coarse_member.call(id):
					moved = true
			var activity: int = P.Activity.WALK if moved else P.Activity.REST
			# Credit only a complete, stationary, continuously approved
			# active sleep interval. No coarse/offscreen or first-sample credit.
			if sleeping.has(id) and completed_sleep(id,actor,visible,now):
				activity = P.Activity.SLEEP
			if not _needs.advance(id,now,activity):
				return false
		_samples[id] = {"pixel":pixel,"floor":actor["floor"],"active":visible}
		var values: Vector4i = _needs.view(id)["values"]
		# Shelter retains the C02a fallback; Living World uses its stable
		# identity profile. Critical needs still outrank personality.
		var caution: int = personality.call(id) if personality.is_valid() else (100 if id%4 == 0 else 0)
		var threatened: bool = visible and actor["state"] == Registry.State.FLEE
		_intents[id] = Priority.choose(values,threatened,caution,_intents.get(id,-1),true)
	_last_tick = now
	return true

# Shared gate for physiology and wound recovery. Call before advancing the observer.
func completed_sleep(id: int,actor: Dictionary,active: bool,now: int) -> bool:
	var prior: Dictionary = _samples.get(id,{})
	return not prior.is_empty() and active and prior["active"] and prior["pixel"] == actor["pixel"] and prior["floor"] == actor["floor"] and actor["state"] == Registry.State.ROUTINE and now-_last_tick == 6

func view(id: int) -> Dictionary:
	var row: Dictionary = _needs.view(id)
	if not row.is_empty():
		row["intent"] = _intents[id]
	return row

func snapshot() -> Dictionary:
	return _needs.snapshot()

## Complete continuation state, including the previous movement sample and
## hysteresis. Dead/transformed actors can disappear between observer cycles.
func checkpoint(actors: RefCounted) -> Dictionary:
	var rows: Array = []
	for id in actors.all_ids():
		var actor: Dictionary = actors.actor_view(id)
		if id == actors.player_id() or actor["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			continue
		var entry: Dictionary = _needs.view(id)
		if entry.is_empty():
			# Explicit unsampled marker: a newly spawned actor may exist
			# between observer cycles. Preserve that fact across saves.
			rows.append({"id":id,"tick":-1,"hunger":0,"thirst":0,"energy":P.LIMIT,"stamina":P.LIMIT,
				"intent":-1,"pixel":actor["pixel"],"floor":actor["floor"],"active":id in actors.active_ids()})
			continue
		if not _samples.has(id) or not _intents.has(id):
			return {}
		var v: Vector4i = entry["values"]
		var sample: Dictionary = _samples[id]
		rows.append({"id":id,"tick":entry["tick"],"hunger":v.x,"thirst":v.y,"energy":v.z,"stamina":v.w,
			"intent":_intents[id],"pixel":sample["pixel"],"floor":sample["floor"],"active":sample["active"]})
	return {"tick":_last_tick,"records":rows}

func restore_checkpoint(data: Dictionary, clock: RefCounted, actors: RefCounted) -> bool:
	if not clock is Clock or not actors is Registry or data.size() != 2 or typeof(data.get("tick")) != TYPE_INT or typeof(data.get("records")) != TYPE_ARRAY:
		return false
	var now: int = clock.day_index()*Clock.TICKS_PER_DAY + clock.tick_of_day()
	var tick: int = data["tick"]
	if tick < 0 or tick > now or data["records"].size() > Needs.MAX_ACTORS:
		return false
	var staged_samples: Dictionary = {}
	var staged_intents: Dictionary = {}
	var needs_rows: Array = []
	var expected: Array[int] = []
	for id in actors.all_ids():
		if id != actors.player_id() and actors.actor_view(id)["state"] in [Registry.State.ROUTINE,Registry.State.FLEE]:
			expected.append(id)
	if data["records"].size() != expected.size():
		return false
	for i in range(expected.size()):
		var row: Variant = data["records"][i]
		if not row is Dictionary or row.size() != 10:
			return false
		for key in ["id","tick","hunger","thirst","energy","stamina","intent","floor"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		if row["id"] != expected[i] or row["floor"] not in [0,1]:
			return false
		if typeof(row.get("pixel")) != TYPE_VECTOR2I or not Movement.in_world(row["pixel"]) or typeof(row.get("active")) != TYPE_BOOL:
			return false
		if row["tick"] == -1:
			var newcomer: Dictionary = actors.actor_view(row["id"])
			if row["intent"] != -1 or row["hunger"] != 0 or row["thirst"] != 0 or row["energy"] != P.LIMIT or row["stamina"] != P.LIMIT or row["pixel"] != newcomer["pixel"] or row["floor"] != newcomer["floor"] or row["active"] != (row["id"] in actors.active_ids()):
				return false
			continue
		if row["tick"] != tick or row["intent"] < Priority.Intent.TASK or row["intent"] > Priority.Intent.FLEE:
			return false
		needs_rows.append({"id":row["id"],"tick":tick,"hunger":row["hunger"],"thirst":row["thirst"],"energy":row["energy"],"stamina":row["stamina"]})
		staged_samples[row["id"]] = {"pixel":row["pixel"],"floor":row["floor"],"active":row["active"]}
		staged_intents[row["id"]] = row["intent"]
	var staged := Needs.new()
	if not staged.restore({"schema":1,"records":needs_rows},now):
		return false
	_needs = staged
	_samples = staged_samples
	_intents = staged_intents
	_last_tick = tick
	return true

## Critical categories, highest need first, water on ties.
func ration_categories(id: int) -> Array[String]:
	var result: Array[String] = []
	var entry: Dictionary = view(id)
	if entry.is_empty() or entry["intent"] == Priority.Intent.FLEE:
		return result
	var v: Vector4i = entry["values"]
	if v.y >= v.x:
		if v.y >= Needs.RATION_TRIGGER:
			result.append("water")
		if v.x >= Needs.RATION_TRIGGER:
			result.append("food")
	else:
		if v.x >= Needs.RATION_TRIGGER:
			result.append("food")
		if v.y >= Needs.RATION_TRIGGER:
			result.append("water")
	return result

func consume_ration(id: int,item: String,debit: Callable,caution: int = -1) -> bool:
	var entry: Dictionary = view(id)
	if entry.is_empty() or entry["intent"] == Priority.Intent.FLEE:
		return false
	if not _needs.consume_ration(id,item,debit):
		return false
	_intents[id] = Priority.choose(_needs.view(id)["values"],false,caution if caution>=0 else (100 if id%4 == 0 else 0),entry["intent"],true)
	return true
