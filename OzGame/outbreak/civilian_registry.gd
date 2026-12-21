extends RefCounted
## Bounded, authoritative entity registry for the DEV neighborhood.
## Scene instances are not owners. Active IDs are a derived view, never a second registry.
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Infection = preload("res://outbreak/infection_state.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
enum State { ROUTINE, FLEE, TRANSFORMED, DEAD }
# Live Shelter observes confirmed nonlethal infected hits on civilians.
# Never emitted by gradual injury damage or player attacks.
signal npc_wounded(id: int, damage: int)
const MAX_ENTITIES: int = 256
const MAX_ACTIVE: int = 32
const MAX_HEALTH: int = 100
# DEV player-only melee reach; saved shared policy remains the NPC baseline.
const PLAYER_MIN_REACH: int = 24
var _combat_policy: Array[int] = []
var _player_id: int = 0
# Optional Shelter geometry; simulation owns the strong reference.
var _shelter_geometry: WeakRef

var _records: Dictionary = {}
var _next_id: int = 1
var _configured: bool = false
var _durations: Array = []
var _chance: int = 0
var _seed: int = 1
var _center := Vector2i.ZERO
var _has_center: bool = false
# Derived membership only. Never persisted; callers receive independent arrays.
var _active_dirty: bool = true
var _active_cache: Array[int] = []

func configure(durations: Array, chance: Variant, seed: Variant) -> bool:
	if _configured:
		return false
	var probe = Infection.new()
	if not probe.configure(durations, chance, seed):
		return false
	_durations = durations.duplicate()
	_chance = int(chance)
	_seed = int(seed)
	_configured = true
	return true

func _valid_location(chunk: Vector2i, floor: int) -> bool:
	return Terrain.valid_chunk(chunk) and (floor == 0 or (floor == 1 and not Layout.descriptor(chunk).is_empty()))

func spawn(chunk: Vector2i, floor: int = 0) -> int:
	if not _valid_location(chunk, floor):
		return 0
	var pixel := chunk * Terrain.CHUNK_SIZE + Vector2i(32, 32)
	if floor == 1:
		pixel = Vector2i(Layout.descriptor(chunk)["origin"]) + Vector2i(96, 112)
	return spawn_at(pixel, floor)

func spawn_at(pixel: Vector2i, floor: int = 0) -> int:
	if not _configured or _records.size() >= MAX_ENTITIES or not _position_open(pixel, floor):
		return 0
	var chunk := Terrain.chunk_at(Vector2(pixel))
	var id: int = _next_id
	var infection = Infection.new()
	var seed: int = (_seed - 1 + id - 1) % (Infection.RNG_MODULUS - 1) + 1
	if not infection.configure(_durations, _chance, seed):
		return 0
	_records[id] = {"chunk": chunk, "pixel": pixel, "floor": floor, "state": State.ROUTINE, "infection": infection, "health": MAX_HEALTH, "cooldown": 0}
	_next_id += 1
	_active_dirty = true
	return id

func count() -> int:
	return _records.size()

func entity(id: int) -> Dictionary:
	if not _records.has(id):
		return {}
	var r: Dictionary = _records[id]
	return {"id": id, "chunk": r["chunk"], "pixel": r["pixel"], "floor": r["floor"], "state": r["state"],
		"infection": r["infection"].snapshot(), "health": r["health"], "cooldown": r["cooldown"]}

func actor_view(id: int) -> Dictionary:
	# Fresh scalar-only projection for runtime consumers. No policy/RNG copy,
	# no reference to the internal record or Infection object.
	if not _records.has(id):
		return {}
	var r: Dictionary = _records[id]
	return {"id": id, "chunk": r["chunk"], "pixel": r["pixel"], "floor": r["floor"], "state": r["state"],
		"infection_stage": r["infection"].stage(), "health": r["health"], "cooldown": r["cooldown"]}

func sync_active(center: Vector2i) -> bool:
	if not Terrain.valid_chunk(center):
		return false
	if not _has_center or _center != center:
		_active_dirty = true
	_center = center
	_has_center = true
	return true

func active_ids() -> Array[int]:
	if not _has_center:
		return []
	if _active_dirty:
		var wanted := Terrain.wanted_chunks(_center)
		var ids: Array = _records.keys()
		ids.sort()
		_active_cache.clear()
		for id in ids:
			var r: Dictionary = _records[id]
			if r["state"] != State.DEAD and wanted.has(r["chunk"]):
				_active_cache.append(int(id))
				if _active_cache.size() == MAX_ACTIVE:
					break
		_active_dirty = false
	return _active_cache.duplicate()

# Capacity-limited actors inside the streamed area are NOT remote.
func outside_active_region(id: int) -> bool:
	if not _has_center or not _records.has(id):
		return false
	var offset: Vector2i = _records[id]["chunk"]-_center
	return absi(offset.x) > Terrain.ACTIVE_RADIUS or absi(offset.y) > Terrain.ACTIVE_RADIUS

func set_threat(id: int, threatened: bool) -> bool:
	if id == _player_id or not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] != State.ROUTINE and r["state"] != State.FLEE:
		return false
	r["state"] = State.FLEE if threatened else State.ROUTINE
	return true

func relocate(id: int, chunk: Vector2i) -> bool:
	# Logical ground-chunk handoff only. Navigation/physical validation belongs to later integration.
	if id == _player_id or not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	var origin: Vector2i = r["chunk"]
	if r["state"] == State.DEAD or not _valid_location(chunk, int(r["floor"])):
		return false
	if chunk == origin:
		return true
	if r["floor"] != 0 or absi(chunk.x - origin.x) + absi(chunk.y - origin.y) != 1:
		return false
	# Coarse handoff remains explicit; this is not a walked path.
	var pixel := chunk * Terrain.CHUNK_SIZE + Vector2i(32, 32)
	if not _position_open(pixel, 0):
		return false
	r["chunk"] = chunk
	r["pixel"] = pixel
	_active_dirty = true
	return true

func move_step(id: int, delta: Vector2i) -> bool:
	if id == _player_id or not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] != State.ROUTINE and r["state"] != State.FLEE:
		return false
	var pixel: Vector2i = r["pixel"]
	if not _step_open(pixel, delta, int(r["floor"])):
		return false
	var destination := pixel + delta
	var chunk := Terrain.chunk_at(Vector2(destination))
	if chunk != r["chunk"]:
		_active_dirty = true
	r["pixel"] = destination
	r["chunk"] = chunk
	return true

func steer(id: int, target: Vector2i) -> bool:
	# One logical pixel per command; target is a waypoint or a threat, not a path.
	if id == _player_id or not _records.has(id) or not Movement.in_world(target):
		return false
	var r: Dictionary = _records[id]
	if r["state"] != State.ROUTINE and r["state"] != State.FLEE:
		return false
	var pixel: Vector2i = r["pixel"]
	var best := best_cardinal_step(pixel, int(r["floor"]), target, r["state"] == State.FLEE)
	return move_step(id, best)

func expose(id: int) -> bool:
	# Player infection needs its own gameplay contract; disabled in this preview.
	if id == _player_id or not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] == State.DEAD or r["state"] == State.TRANSFORMED:
		return false
	return r["infection"].expose()

func mark_dead(id: int) -> bool:
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] == State.DEAD:
		return false
	r["state"] = State.DEAD
	r["health"] = 0
	r["cooldown"] = 0
	_active_dirty = true
	return true

func advance_ticks(ticks: Variant = 1) -> bool:
	if not _configured or typeof(ticks) != TYPE_INT or ticks < 0 or ticks > Infection.MAX_BATCH:
		return false
	# All records are configured on insertion. Offscreen records retain infection time.
	# No per-tick loop: bounded by MAX_ENTITIES and O01's bounded transitions.
	for id in _records:
		var r: Dictionary = _records[id]
		if r["state"] == State.DEAD:
			continue
		r["cooldown"] = maxi(0, int(r["cooldown"]) - int(ticks))
		if r["state"] == State.TRANSFORMED:
			continue
		r["infection"].advance_ticks(ticks)
		if r["infection"].stage() == Infection.Stage.TRANSFORMED:
			r["state"] = State.TRANSFORMED
	return true

func move_infected_step(id: int, delta: Vector2i) -> bool:
	if not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if r["state"] != State.TRANSFORMED:
		return false
	var pixel: Vector2i = r["pixel"]
	if not _step_open(pixel, delta, int(r["floor"])):
		return false
	var destination := pixel + delta
	var chunk := Terrain.chunk_at(Vector2(destination))
	if chunk != r["chunk"]:
		_active_dirty = true
	r["pixel"] = destination
	r["chunk"] = chunk
	return true

func configure_combat(reach: Variant, civilian_damage: Variant, infected_damage: Variant, cooldown_ticks: Variant) -> bool:
	if not _configured or not _combat_policy.is_empty():
		return false
	for value in [reach, civilian_damage, infected_damage, cooldown_ticks]:
		if typeof(value) != TYPE_INT or value <= 0:
			return false
	if reach > Sense.MAX_RANGE or civilian_damage > MAX_HEALTH or infected_damage > MAX_HEALTH or cooldown_ticks > Infection.MAX_BATCH:
		return false
	_combat_policy.assign([reach, civilian_damage, infected_damage, cooldown_ticks])
	return true

func combat_configured() -> bool:
	return not _combat_policy.is_empty()

func attack(attacker_id: int, target_id: int) -> bool:
	# Abstract game action. Reject without mutation unless all current-state gates pass.
	if not combat_configured() or attacker_id == target_id:
		return false
	var active := active_ids()
	if not active.has(attacker_id) or not active.has(target_id):
		return false
	var attacker: Dictionary = _records[attacker_id]
	var target: Dictionary = _records[target_id]
	if attacker["state"] == State.DEAD or target["state"] == State.DEAD or attacker["cooldown"] != 0:
		return false
	var infected: bool = attacker["state"] == State.TRANSFORMED
	if infected == (target["state"] == State.TRANSFORMED):
		return false
	var reach: int = player_combat_reach() if attacker_id == _player_id else combat_reach()
	if not can_sense(attacker["pixel"], attacker["floor"], target["pixel"], target["floor"], reach):
		return false
	var damage: int = _combat_policy[2] if infected else _combat_policy[1]
	attacker["cooldown"] = _combat_policy[3]
	target["health"] = maxi(0, int(target["health"]) - damage)
	if target["health"] == 0:
		mark_dead(target_id)
	elif infected and target_id != _player_id:
		npc_wounded.emit(target_id,damage)
	return true

func all_ids() -> Array[int]:
	var result: Array[int] = []
	result.assign(_records.keys())
	result.sort()
	return result

func snapshot() -> Dictionary:
	if not _configured:
		return {}
	var rows: Array = []
	for id in all_ids():
		rows.append(entity(id))
	return {"schema": 1, "durations": _durations.duplicate(), "chance": _chance,
		"seed": _seed, "combat": _combat_policy.duplicate(), "center": _center,
		"has_center": _has_center, "next_id": _next_id, "entities": rows}

static func _same_ints(value: Variant, expected: Array) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != expected.size():
		return false
	for i in range(expected.size()):
		if typeof(value[i]) != TYPE_INT or value[i] != expected[i]:
			return false
	return true

func restore(data: Dictionary) -> bool:
	# Validate every record into fresh objects before replacing authority.
	if not _configured or _player_id != 0 or data.size() != 9:
		return false
	for key in ["schema", "chance", "seed", "next_id"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != 1 or data["chance"] != _chance or data["seed"] != _seed:
		return false
	if not _same_ints(data.get("durations"), _durations) or not _same_ints(data.get("combat"), _combat_policy):
		return false
	if typeof(data.get("center")) != TYPE_VECTOR2I or typeof(data.get("has_center")) != TYPE_BOOL:
		return false
	var center: Vector2i = data["center"]
	if not Terrain.valid_chunk(center) or (not data["has_center"] and center != Vector2i.ZERO):
		return false
	var rows: Variant = data.get("entities")
	if typeof(rows) != TYPE_ARRAY or rows.size() > MAX_ENTITIES or data["next_id"] != rows.size() + 1:
		return false
	var staged: Dictionary = {}
	var expected_id: int = 1
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 8:
			return false
		for key in ["id", "floor", "state", "health", "cooldown"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		if row["id"] != expected_id or typeof(row.get("pixel")) != TYPE_VECTOR2I or typeof(row.get("chunk")) != TYPE_VECTOR2I:
			return false
		var pixel: Vector2i = row["pixel"]
		var floor: int = row["floor"]
		var state: int = row["state"]
		var health: int = row["health"]
		var cooldown: int = row["cooldown"]
		if not Movement.in_world(pixel) or not _position_open(pixel, floor) or row["chunk"] != Terrain.chunk_at(Vector2(pixel)):
			return false
		if state < State.ROUTINE or state > State.DEAD or health < 0 or health > MAX_HEALTH:
			return false
		if (state == State.DEAD) != (health == 0):
			return false
		var max_cooldown: int = 0 if _combat_policy.is_empty() else _combat_policy[3]
		if cooldown < 0 or cooldown > max_cooldown or (state == State.DEAD and cooldown != 0):
			return false
		if typeof(row.get("infection")) != TYPE_DICTIONARY:
			return false
		var infection = Infection.new()
		var seed: int = (_seed - 1 + expected_id - 1) % (Infection.RNG_MODULUS - 1) + 1
		if not infection.configure(_durations, _chance, seed) or not infection.restore(row["infection"]):
			return false
		if state != State.DEAD and ((state == State.TRANSFORMED) != (infection.stage() == Infection.Stage.TRANSFORMED)):
			return false
		staged[expected_id] = {"pixel": pixel, "chunk": row["chunk"], "floor": floor, "state": state,
			"health": health, "cooldown": cooldown, "infection": infection}
		expected_id += 1
	_records = staged
	_next_id = expected_id
	_center = center
	_has_center = data["has_center"]
	_active_dirty = true
	_active_cache.clear()
	return true

func bind_player(id: int, restoring: bool = false) -> bool:
	# The first identity gets stable priority in the existing active-ID budget.
	if _player_id != 0 or id != 1 or not _records.has(id):
		return false
	var r: Dictionary = _records[id]
	if (r["state"] != State.ROUTINE and not (restoring and r["state"] == State.DEAD)) or r["infection"].stage() != Infection.Stage.HEALTHY:
		return false
	_player_id = id
	return true

func player_id() -> int:
	return _player_id

func sync_player_position(pixel: Vector2i, floor: int) -> bool:
	# Trusted scene adapter: continuous physics is handled by CharacterBody2D.
	# Registry owns the quantized simulation sample, not the camera/body transform.
	if _player_id == 0 or not Movement.in_world(pixel) or not _position_open(pixel, floor):
		return false
	var r: Dictionary = _records[_player_id]
	if r["state"] != State.ROUTINE:
		return false
	var previous: Vector2i = r["pixel"]
	if absi(pixel.x - previous.x) > Movement.MAX_STEP or absi(pixel.y - previous.y) > Movement.MAX_STEP:
		return false
	var chunk := Terrain.chunk_at(Vector2(pixel))
	if _shelter_geometry != null and floor == r["floor"] and not can_sense(previous,floor,pixel,floor,16):
		return false
	if floor != r["floor"]:
		var descriptor := Layout.descriptor(chunk)
		if descriptor.is_empty() or chunk != r["chunk"] or not Layout.stair_rect().has_point(Vector2(pixel - Vector2i(descriptor["origin"]))):
			return false
	if chunk != r["chunk"]:
		_active_dirty = true
	r["pixel"] = pixel
	r["chunk"] = chunk
	r["floor"] = floor
	return true

func combat_reach() -> int:
	return 0 if _combat_policy.is_empty() else _combat_policy[0]

func player_combat_reach() -> int:
	if not combat_configured() or _player_id == 0:
		return 0
	return mini(Sense.MAX_RANGE,maxi(combat_reach(),PLAYER_MIN_REACH))

# Trusted Survival simulation only. Do not expose as a player command.
func apply_survival_damage(actor_id: int, amount: Variant) -> bool:
	if actor_id <= 0 or actor_id != _player_id or not _records.has(actor_id):
		return false
	if typeof(amount) != TYPE_INT or amount <= 0 or amount > MAX_HEALTH:
		return false
	var r: Dictionary = _records[actor_id]
	if r["state"] != State.ROUTINE:
		return false
	r["health"] = maxi(0, int(r["health"]) - int(amount))
	if r["health"] == 0:
		mark_dead(actor_id)
	return true

# Internal wound settlement. Preserve the existing player-only entry point
# and do not turn bleeding damage into a fresh combat wound.
func apply_npc_injury_damage(actor_id: int, amount: Variant) -> bool:
	if actor_id <= 0 or actor_id == _player_id or not _records.has(actor_id):
		return false
	if typeof(amount) != TYPE_INT or amount <= 0 or amount > MAX_HEALTH:
		return false
	var r: Dictionary = _records[actor_id]
	if r["state"] not in [State.ROUTINE,State.FLEE]:
		return false
	r["health"] = maxi(0,int(r["health"])-int(amount))
	if r["health"] == 0:
		mark_dead(actor_id)
	return true

# Trusted configuration only, after the matching world/placement are staged.
# No direct preload of Placement: it already depends on this registry.
func attach_shelter(site: RefCounted) -> bool:
	if not _configured or _shelter_geometry != null or site == null:
		return false
	var script: Script = site.get_script()
	if script == null or script.resource_path != "res://shelter/placement.gd" or not site.owns_registry(self):
		return false
	for id in _records:
		var row: Dictionary = _records[id]
		if site.blocked_at(row["pixel"],row["floor"]):
			return false
	_shelter_geometry = weakref(site)
	return true

func _position_open(pixel: Vector2i, floor: int) -> bool:
	if not Movement.walkable(pixel,floor):
		return false
	if _shelter_geometry == null:
		return true
	var site: RefCounted = _shelter_geometry.get_ref()
	return site != null and not site.blocked_at(pixel,floor)

func _step_open(origin: Vector2i, delta: Vector2i, floor: int) -> bool:
	if _shelter_geometry == null:
		return Movement.can_step(origin,delta,floor)
	var site: RefCounted = _shelter_geometry.get_ref()
	return site != null and site.can_step(origin,delta,floor)

func can_sense(origin: Vector2i, origin_floor: int, target: Vector2i, target_floor: int, reach: int) -> bool:
	if _shelter_geometry == null:
		return Sense.can_sense(origin,origin_floor,target,target_floor,reach)
	var site: RefCounted = _shelter_geometry.get_ref()
	return site != null and site.can_sense(origin,origin_floor,target,target_floor,reach)

func best_cardinal_step(pixel: Vector2i, floor: int, target: Vector2i, flee: bool = false) -> Vector2i:
	if _shelter_geometry == null:
		return Movement.best_cardinal_step(pixel,floor,target,flee)
	var best := Vector2i.ZERO
	var score: int = (pixel-target).length_squared()
	for direction in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		var delta: Vector2i = direction
		var candidate: int = (pixel+delta-target).length_squared()
		if (flee and candidate <= score) or (not flee and candidate >= score):
			continue
		if not _step_open(pixel,delta,floor):
			continue
		best = delta
		score = candidate
	return best

# Trusted controller only. The same cooldown is used for actors and structures.
# A candidate is recomputed from current geometry at resolution time.
const NO_STRUCTURE := Vector3i(0,0,-1)

func structural_target(id: int, remembered: Vector2i) -> Vector3i:
	if _shelter_geometry == null or not combat_configured() or not active_ids().has(id):
		return NO_STRUCTURE
	var actor: Dictionary = _records[id]
	if actor["state"] != State.TRANSFORMED:
		return NO_STRUCTURE
	var site: RefCounted = _shelter_geometry.get_ref()
	if site == null:
		return NO_STRUCTURE
	return site.first_attackable_obstacle(actor["pixel"],actor["floor"],remembered,combat_reach())

func attack_structure(id: int, cell: Vector3i, remembered: Vector2i) -> bool:
	if cell == NO_STRUCTURE or structural_target(id,remembered) != cell:
		return false
	var actor: Dictionary = _records[id]
	if actor["cooldown"] != 0:
		return false
	var site: RefCounted = _shelter_geometry.get_ref()
	if site == null or not site.damage_structure(cell,_combat_policy[2]):
		return false
	actor["cooldown"] = _combat_policy[3]
	return true
