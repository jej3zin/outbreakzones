extends RefCounted
## H05a: authoritative bounded base claims. Claims never own or duplicate structures.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const Placement = preload("res://shelter/placement.gd")
const MAX_BASES: int = 32
const MAX_SIDE: int = 16
const SCHEMA: int = 1
var _actors: RefCounted
var _bases: Dictionary = {}
var _next_id: int = 1
var _active_id: int = 0
# L01: immutable founding identity; independent claims are never player-owned.
var _independent: Dictionary = {}
var _unseeded: Dictionary = {}

func configure(actors: RefCounted) -> bool:
	if _actors != null or not actors is Registry or actors.player_id() != 1:
		return false
	_actors = actors
	return true

func owns_registry(actors: RefCounted) -> bool:
	return _actors != null and _actors == actors

static func valid_bounds(bounds: Rect2i) -> bool:
	return bounds.size.x > 0 and bounds.size.y > 0 and bounds.size.x <= MAX_SIDE and bounds.size.y <= MAX_SIDE and bounds.position.x >= Placement.MIN_CELL and bounds.position.y >= Placement.MIN_CELL and bounds.position.x <= Placement.MAX_CELL and bounds.position.y <= Placement.MAX_CELL and bounds.end.x <= Placement.MAX_CELL+1 and bounds.end.y <= Placement.MAX_CELL+1

func _player_inside(bounds: Rect2i) -> bool:
	return _actors != null and _actor_inside(bounds,_actors.player_id())

func worker_inside(id: int, worker: int) -> bool:
	return _actors != null and worker != _actors.player_id() and _bases.has(id) and _bases[id]["claimed"] and _actor_inside(_bases[id]["bounds"],worker)

func _actor_inside(bounds: Rect2i, actor_id: int) -> bool:
	if _actors == null:
		return false
	var actor: Dictionary = _actors.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0:
		return false
	var pixel: Vector2i = actor["pixel"]
	var cell := Vector2i(floori(float(pixel.x)/Terrain.TILE_SIZE),floori(float(pixel.y)/Terrain.TILE_SIZE))
	return bounds.has_point(cell)

func _claim(bounds: Rect2i) -> int:
	if not valid_bounds(bounds) or _bases.size() >= MAX_BASES:
		return 0
	for row in _bases.values():
		if bounds.intersects(row["bounds"]):
			return 0
	var id: int = _next_id
	_next_id += 1
	_bases[id] = {"id":id,"bounds":bounds,"claimed":true}
	return id

func create_base(bounds: Variant) -> int:
	if typeof(bounds) != TYPE_RECT2I or not valid_bounds(bounds) or not _player_inside(bounds):
		return 0
	var id := _claim(bounds)
	if id != 0:
		_active_id = id
	return id

# Trusted generation only; no player command creates or claims these bases.
func create_independent(bounds: Variant,founder: int) -> int:
	if _actors == null or founder == _actors.player_id() or founder in _independent.values() or typeof(bounds) != TYPE_RECT2I or not valid_bounds(bounds) or not _actor_inside(bounds,founder):
		return 0
	var id := _claim(bounds)
	if id != 0:
		_independent[id] = founder
		_unseeded[id] = true
	return id

func is_independent(id: int) -> bool:
	return _independent.has(id)

func founding_actor(id: int) -> int:
	return _independent.get(id,0)

func has_independent() -> bool:
	return not _independent.is_empty()

func independent_ids() -> Array:
	var ids := _independent.keys()
	ids.sort()
	return ids

func take_generation_slot(id: int) -> bool:
	return _unseeded.erase(id)

func independent_checkpoint() -> Array:
	var rows := []
	for id in independent_ids():
		rows.append({"base":id,"founder":_independent[id]})
	return rows

# Restore only into newly reconstructed graph; never grants seed resources.
func restore_independent(rows: Array) -> bool:
	if _actors == null or not _independent.is_empty() or not _unseeded.is_empty() or rows.is_empty() or rows.size() > MAX_BASES:
		return false
	var staged := {}
	var founders := {}
	var previous := 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("base")) != TYPE_INT or typeof(row.get("founder")) != TYPE_INT:
			return false
		var id: int = row["base"]
		var founder: int = row["founder"]
		if id <= previous or id == _active_id or not _bases.get(id,{}).get("claimed",false) or founder == _actors.player_id() or founders.has(founder) or _actors.actor_view(founder).is_empty():
			return false
		staged[id] = founder
		founders[founder] = true
		previous = id
	_independent = staged
	return true

func player_may_modify(cell: Variant) -> bool:
	return typeof(cell) == TYPE_VECTOR3I and not is_independent(base_at(Vector3i(cell.x,cell.y,0)))

# The upper/right half-open boundary is excluded. Even sizes use the
# same anchor cell on creation and expansion, including negative coordinates.
static func centered(anchor: Vector2i, size: Vector2i) -> Rect2i:
	var half := Vector2i(size.x >> 1,size.y >> 1)
	return Rect2i(anchor-half,size)

static func expansion(old: Rect2i) -> Rect2i:
	return centered(old.get_center(),Vector2i(MAX_SIDE,MAX_SIDE))

func expand_community(id: int) -> bool:
	if not can_access_stock(id):
		return false
	var old: Rect2i = _bases[id]["bounds"]
	var next := expansion(old)
	if next == old or not next.encloses(old) or not valid_bounds(next):
		return false
	for other in _bases:
		if id != other and next.intersects(_bases[other]["bounds"]):
			return false
	_bases[id]["bounds"] = next
	return true

func occupy(id: int) -> bool:
	if is_independent(id) or not _bases.has(id) or not _player_inside(_bases[id]["bounds"]):
		return false
	# An existing claim is selected, or an abandoned claim reclaimed.
	if _active_id == id and _bases[id]["claimed"]:
		return false
	_bases[id]["claimed"] = true
	_active_id = id
	return true

func abandon(id: int) -> bool:
	if is_independent(id) or not _bases.has(id) or not _bases[id]["claimed"] or not _player_inside(_bases[id]["bounds"]):
		return false
	_bases[id]["claimed"] = false
	if _active_id == id:
		_active_id = 0
	return true

func active_id() -> int:
	return _active_id

func base_at(cell: Vector3i) -> int:
	if cell.z != 0:
		return 0
	for id in _bases:
		var bounds: Rect2i = _bases[id]["bounds"]
		if bounds.has_point(Vector2i(cell.x,cell.y)):
			return id
	return 0

func base_view(id: int) -> Dictionary:
	var row: Dictionary = _bases.get(id,{})
	return row.duplicate(true)

func snapshot() -> Dictionary:
	if _actors == null:
		return {}
	var rows: Array = []
	var ids: Array = _bases.keys()
	ids.sort()
	for id in ids:
		rows.append(base_view(id))
	return {"schema":SCHEMA,"next_id":_next_id,"active_id":_active_id,"bases":rows}

func restore(data: Dictionary) -> bool:
	# Complete validation before replacing live claims. No implicit occupation.
	if _actors == null or not _independent.is_empty() or data.size() != 4:
		return false
	for key in ["schema","next_id","active_id"]:
		if typeof(data.get(key)) != TYPE_INT:
			return false
	if data["schema"] != SCHEMA or typeof(data.get("bases")) != TYPE_ARRAY:
		return false
	var rows: Array = data["bases"]
	if rows.size() > MAX_BASES or data["next_id"] != rows.size()+1:
		return false
	var staged: Dictionary = {}
	var expected: int = 1
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 3 or typeof(row.get("id")) != TYPE_INT or row["id"] != expected or typeof(row.get("bounds")) != TYPE_RECT2I or typeof(row.get("claimed")) != TYPE_BOOL:
			return false
		var bounds: Rect2i = row["bounds"]
		if not valid_bounds(bounds):
			return false
		for prior in staged.values():
			if bounds.intersects(prior["bounds"]):
				return false
		staged[expected] = row.duplicate(true)
		expected += 1
	var active: int = data["active_id"]
	if active != 0 and (not staged.has(active) or not staged[active]["claimed"]):
		return false
	_bases = staged
	_next_id = expected
	_active_id = active
	return true

# Stock interactions require a living player physically inside a claimed base.
func can_access_stock(id: int) -> bool:
	return not is_independent(id) and _bases.has(id) and _bases[id]["claimed"] and _player_inside(_bases[id]["bounds"])
