extends RefCounted
## H02a trusted ground placement adapter. No UI or physical bodies yet.
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
const Containers = preload("res://survival/container_registry.gd")
const Construction = preload("res://shelter/construction.gd")
const MIN_CELL: int = -32
const MAX_CELL: int = 31
const REACH: int = 64
const CLEARANCE: int = 8
var _actors: RefCounted
var _crop_guard: WeakRef
var _site = Construction.new()

static func center(cell: Vector3i) -> Vector2i:
	return Vector2i(cell.x, cell.y) * Terrain.TILE_SIZE + Vector2i.ONE * (Terrain.TILE_SIZE / 2)

static func footprint(cell: Vector3i) -> Rect2:
	return Rect2(Vector2(Vector2i(cell.x, cell.y) * Terrain.TILE_SIZE), Vector2.ONE * Terrain.TILE_SIZE)

static func allowed_cell(cell: Vector3i) -> bool:
	if cell.z != 0 or cell.x < MIN_CELL or cell.x > MAX_CELL or cell.y < MIN_CELL or cell.y > MAX_CELL:
		return false
	var tile: int = Terrain.tile_at(Vector2i(cell.x, cell.y))
	if tile not in [Terrain.Terrain.GRASS, Terrain.Terrain.GRASS_ALT, Terrain.Terrain.DIRT, Terrain.Terrain.PARKING]:
		return false
	var pixel := center(cell)
	if not Movement.walkable(pixel, 0):
		return false
	var building: Dictionary = Layout.descriptor(Terrain.chunk_at(Vector2(pixel)))
	if not building.is_empty():
		var bounds := Rect2(Vector2(building["origin"]), Vector2(Layout.SIZE))
		if bounds.intersects(footprint(cell).grow(CLEARANCE), true):
			return false
	return true

func configure(actors: RefCounted) -> bool:
	if _actors != null or not actors is Registry or actors.player_id() <= 0:
		return false
	var cells: Array = []
	for y in range(MIN_CELL, MAX_CELL + 1):
		for x in range(MIN_CELL, MAX_CELL + 1):
			var cell := Vector3i(x, y, 0)
			if allowed_cell(cell):
				cells.append(cell)
	if not _site.configure(cells):
		return false
	_actors = actors
	return true

func owns_registry(actors: RefCounted) -> bool:
	return _actors != null and _actors == actors

func can_place(supplies: RefCounted, cell: Variant) -> bool:
	return _actors != null and _can_place_as(supplies,cell,_actors.player_id())

func _can_place_as(supplies: RefCounted, cell: Variant, actor_id: int) -> bool:
	if _actors == null or not supplies is Containers or not supplies.owns_registry(_actors) or typeof(cell) != TYPE_VECTOR3I:
		return false
	if not allowed_cell(cell) or not _site.kind_at(cell).is_empty() or crop_occupied(cell):
		return false
	var owner: Dictionary = _actors.actor_view(actor_id)
	if owner.is_empty() or owner["state"] != Registry.State.ROUTINE:
		return false
	if not _can_interact(owner,cell):
		return false
	var blocked := footprint(cell).grow(CLEARANCE)
	for id in _actors.all_ids():
		var actor: Dictionary = _actors.actor_view(id)
		if not actor.is_empty() and actor["floor"] == cell.z and blocked.has_point(Vector2(actor["pixel"])):
			return false
	# Include empty containers; their topology is persistent.
	for row in supplies.snapshot()["containers"]:
		if row["floor"] == cell.z and blocked.has_point(Vector2(row["pixel"])):
			return false
	return true

func build(supplies: RefCounted, cell: Variant, kind: String) -> bool:
	if not can_place(supplies, cell):
		return false
	return supplies.build_structure(_actors.player_id(), _site, cell, kind)

func snapshot() -> Dictionary:
	return _site.snapshot()

# Repair is an interaction with an existing structure, not new placement.
func repair(supplies: RefCounted, cell: Variant) -> bool:
	if _actors == null or not supplies is Containers or not supplies.owns_registry(_actors) or typeof(cell) != TYPE_VECTOR3I:
		return false
	if _site.kind_at(cell).is_empty():
		return false
	var owner: Dictionary = _actors.actor_view(_actors.player_id())
	if owner.is_empty() or owner["state"] != Registry.State.ROUTINE:
		return false
	if not _can_interact(owner,cell):
		return false
	return supplies.repair_structure(_actors.player_id(),_site,cell)

# Trusted simulation only. Actor attack eligibility and day scheduler are
# separate future integrations; these are not UI commands.
func damage_structure(cell: Variant, amount: Variant) -> bool:
	return _site.damage(cell,amount)

func wear_days(days: Variant) -> bool:
	return _site.wear_days(days)

func durability_view() -> Dictionary:
	return _site.durability_view()

# Bounded local query: at most nine cells per point. Uses the same full-tile
# footprint as the physical projection. Existing static geometry stays intact.
func blocked_at(pixel: Vector2i, floor: int, radius: int = Movement.RADIUS, ignore: Vector3i = Vector3i(0,0,-1)) -> bool:
	if floor != 0:
		return false
	if radius < 0 or radius > CLEARANCE:
		return true
	if not Movement.in_world(pixel):
		return true
	if _site.structure_count() == 0:
		return false
	var tile := Vector2i(floori(float(pixel.x)/Terrain.TILE_SIZE),floori(float(pixel.y)/Terrain.TILE_SIZE))
	for y in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			var cell := Vector3i(x,y,0)
			if cell != ignore and _site.blocks(cell) and footprint(cell).grow(radius).has_point(Vector2(pixel)):
				return true
	return false

# Every rounded point on the swept line lies in the inclusive endpoint
# envelope. A structure that can block one of those points must have its
# tile in that envelope expanded by the existing foot clearance. If no
# closed structure is present there, the exact pixel loop cannot block.
# The authoritative live geometry is queried directly: no stale cache on
# construction, gate changes, destruction or checkpoint restoration.
func _clear_line(origin: Vector2i, target: Vector2i, floor: int, ignore: Vector3i) -> bool:
	if floor != 0 or _site.structure_count() == 0:
		return true
	if not Movement.in_world(origin) or not Movement.in_world(target):
		return false
	var low := Vector2i(mini(origin.x,target.x),mini(origin.y,target.y)) - Vector2i.ONE * Movement.RADIUS
	var high := Vector2i(maxi(origin.x,target.x),maxi(origin.y,target.y)) + Vector2i.ONE * Movement.RADIUS
	var first := Vector2i(floori(float(low.x)/Terrain.TILE_SIZE),floori(float(low.y)/Terrain.TILE_SIZE))
	var last := Vector2i(floori(float(high.x)/Terrain.TILE_SIZE),floori(float(high.y)/Terrain.TILE_SIZE))
	var potential := false
	for y in range(maxi(first.y,MIN_CELL),mini(last.y,MAX_CELL)+1):
		for x in range(maxi(first.x,MIN_CELL),mini(last.x,MAX_CELL)+1):
			var cell := Vector3i(x,y,0)
			if cell != ignore and _site.blocks(cell):
				potential = true
				break
		if potential:
			break
	if not potential:
		return true
	# Preserve the original conservative sampled intersection for every
	# potentially obstructed line, including endpoint and corner cases.
	var delta := target-origin
	var steps: int = maxi(absi(delta.x),absi(delta.y))
	for i in range(steps+1):
		var point := origin
		if steps > 0:
			point += Vector2i(roundi(float(delta.x)*i/steps),roundi(float(delta.y)*i/steps))
		if blocked_at(point,floor,Movement.RADIUS,ignore):
			return false
	return true

func _can_interact(owner: Dictionary, cell: Vector3i) -> bool:
	return Sense.can_sense(owner["pixel"],owner["floor"],center(cell),cell.z,REACH) and _clear_line(owner["pixel"],center(cell),cell.z,cell)

# Adapter for NPC movement/perception. No global state or existing AI changes.
func can_step(origin: Vector2i, delta: Vector2i, floor: int) -> bool:
	return Movement.can_step(origin,delta,floor) and _clear_line(origin,origin+delta,floor,Vector3i(0,0,-1))

func can_sense(origin: Vector2i, origin_floor: int, target: Vector2i, target_floor: int, reach: int) -> bool:
	return Sense.can_sense(origin,origin_floor,target,target_floor,reach) and _clear_line(origin,target,origin_floor,Vector3i(0,0,-1))

func set_gate(cell: Variant, opened: Variant) -> bool:
	if _actors == null or typeof(cell) != TYPE_VECTOR3I or typeof(opened) != TYPE_BOOL or _site.kind_at(cell) != "gate":
		return false
	var owner: Dictionary = _actors.actor_view(_actors.player_id())
	if owner.is_empty() or owner["state"] != Registry.State.ROUTINE or not _can_interact(owner,cell):
		return false
	if not opened:
		var area := footprint(cell).grow(CLEARANCE)
		for id in _actors.all_ids():
			var actor: Dictionary = _actors.actor_view(id)
			if not actor.is_empty() and actor["floor"] == cell.z and area.has_point(Vector2(actor["pixel"])):
				return false
	return _site.set_gate(cell,opened)

func projection_view() -> Dictionary:
	return _site.projection_view()

# H03c2: first closed obstacle on the line to a previously perceived target.
# No new perception through walls. The ray is bounded by the existing sense range.
const NO_OBSTACLE := Vector3i(0,0,-1)

func first_attackable_obstacle(origin: Vector2i, floor: int, remembered: Vector2i, reach: int) -> Vector3i:
	if floor != 0 or reach <= 0 or reach > Sense.MAX_RANGE or _site.structure_count() == 0:
		return NO_OBSTACLE
	if not Sense.can_sense(origin,floor,remembered,floor,Sense.MAX_RANGE):
		return NO_OBSTACLE
	var delta := remembered-origin
	var steps: int = maxi(absi(delta.x),absi(delta.y))
	if steps == 0:
		return NO_OBSTACLE
	for i in range(steps+1):
		var point := origin + Vector2i(roundi(float(delta.x)*i/steps),roundi(float(delta.y)*i/steps))
		var tile := Vector2i(floori(float(point.x)/Terrain.TILE_SIZE),floori(float(point.y)/Terrain.TILE_SIZE))
		for y in range(tile.y-1,tile.y+2):
			for x in range(tile.x-1,tile.x+2):
				var cell := Vector3i(x,y,0)
				if not _site.blocks(cell):
					continue
				var bounds := footprint(cell)
				if not bounds.grow(Movement.RADIUS).has_point(Vector2(point)):
					continue
				# Measure melee reach to the physical face, not the center of the tile.
				var face := Vector2(clampf(origin.x,bounds.position.x,bounds.end.x),clampf(origin.y,bounds.position.y,bounds.end.y))
				return cell if Vector2(origin).distance_squared_to(face) <= reach*reach else NO_OBSTACLE
	return NO_OBSTACLE

# Loader receives only the already validated, restored Shelter supplies.
# An open gate may contain an actor; closed obstacles cannot overlap actors.
# Resources retain their trusted topology even when a container is empty.
func restore_structures(rows: Dictionary, supplies_state: Dictionary) -> bool:
	if _actors == null or not _site.snapshot().is_empty() or rows.size() > Construction.MAX_STRUCTURES:
		return false
	if typeof(supplies_state.get("containers")) != TYPE_ARRAY:
		return false
	for cell in rows:
		if typeof(cell) != TYPE_VECTOR3I or not allowed_cell(cell) or crop_occupied(cell):
			return false
		var row: Variant = rows[cell]
		if typeof(row) != TYPE_DICTIONARY or typeof(row.get("open")) != TYPE_BOOL:
			return false
		for source in supplies_state["containers"]:
			if source["floor"] == cell.z and footprint(cell).grow(CLEARANCE).has_point(Vector2(source["pixel"])):
				return false
		if row["open"]:
			continue
		for id in _actors.all_ids():
			var actor: Dictionary = _actors.actor_view(id)
			var radius: int = CLEARANCE if id == _actors.player_id() else Movement.RADIUS
			if actor["floor"] == cell.z and footprint(cell).grow(radius).has_point(Vector2(actor["pixel"])):
				return false
	return _site.restore_durability(rows)

func geometry_revision() -> int:
	return _site.geometry_revision()

func structure_count() -> int:
	return _site.structure_count()

func structure_view(cell: Vector3i) -> Dictionary:
	return _site.structure_view(cell)

# Internal daily upkeep, not a player interaction. Only the territorial
# maintenance adapter selects cells and supplies the corresponding base stock.
func maintain_structure(stock: RefCounted, cell: Vector3i) -> bool:
	return _site.repair(stock,cell)

# Territorial ownership has already been checked by the live Survival adapter.
func reinforce(supplies: RefCounted, cell: Variant) -> bool:
	if _actors == null or not supplies is Containers or not supplies.owns_registry(_actors) or typeof(cell) != TYPE_VECTOR3I:
		return false
	if _site.kind_at(cell).is_empty():
		return false
	var owner: Dictionary = _actors.actor_view(_actors.player_id())
	if owner.is_empty() or owner["state"] != Registry.State.ROUTINE or not _can_interact(owner,cell):
		return false
	return supplies.reinforce_structure(_actors.player_id(),_site,cell)

func wear_structure(cell: Variant, amount: Variant) -> bool:
	return _site.wear_structure(cell,amount)

func reinforcement_snapshot() -> Array:
	return _site.reinforcement_snapshot()

func restore_reinforcements(cells: Array) -> bool:
	return _site.restore_reinforcements(cells)

# Agriculture uses natural, unobstructed terrain only. An existing plot can
# contain a walking actor, but a new plot must also pass placement clearance.
func crop_cell_available(supplies: RefCounted, cell: Variant) -> bool:
	if _actors == null or not supplies is Containers or not supplies.owns_registry(_actors) or typeof(cell) != TYPE_VECTOR3I:
		return false
	if not allowed_cell(cell) or not _site.kind_at(cell).is_empty():
		return false
	if Terrain.tile_at(Vector2i(cell.x,cell.y)) not in [Terrain.Terrain.GRASS,Terrain.Terrain.GRASS_ALT,Terrain.Terrain.DIRT]:
		return false
	var area := footprint(cell).grow(CLEARANCE)
	for row in supplies.snapshot()["containers"]:
		if row["floor"] == cell.z and area.has_point(Vector2(row["pixel"])):
			return false
	return true

func can_tend_crop(supplies: RefCounted, cell: Variant, planting: bool) -> bool:
	if not crop_cell_available(supplies,cell):
		return false
	if planting:
		return can_place(supplies,cell)
	var owner: Dictionary = _actors.actor_view(_actors.player_id())
	return not owner.is_empty() and owner["state"] == Registry.State.ROUTINE and _can_interact(owner,cell)

# Bound by the trusted Session only. Weak reference avoids a RefCounted
# cycle (farm -> upkeep/site -> farm); geometry remains non-blocking.
func attach_crop_guard(farm: RefCounted) -> bool:
	if _actors == null or _crop_guard != null or farm == null:
		return false
	var script: Script = farm.get_script()
	if script == null or script.resource_path != "res://shelter/base_agriculture.gd" or not farm.owns_site(self):
		return false
	_crop_guard = weakref(farm)
	return true

func crop_occupied(cell: Variant) -> bool:
	if _crop_guard == null:
		return false
	var farm: RefCounted = _crop_guard.get_ref()
	return farm != null and farm.has_plot(cell)
