extends RefCounted
## C01b. One board per farm. Only the trusted participation adapter calls enroll.
const Route = preload("res://shelter/worker_route.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const MAX_ORDERS := 4096
var _farm: WeakRef
var _actors: RefCounted
var _bases: RefCounted
var _members := {}
var _orders := {}
var _latest := {}

var _routes := {}
var _pending: Array[int] = []

func members_at(base: int) -> Array[int]:
	var result: Array[int] = []
	for worker in _members:
		if _members[worker] == base:
			result.append(worker)
	result.sort()
	return result

func member_base(worker: int) -> int:
	return _members.get(worker,0)

func latest(worker: int) -> Dictionary:
	return view(_latest.get(worker,0))

func next_id() -> int:
	return _orders.size()+1

func member_bounds(worker: int) -> Rect2i:
	if not _members.has(worker):
		return Rect2i()
	var base: Dictionary = _bases.base_view(_members[worker])
	return base["bounds"] if base.get("claimed",false) else Rect2i()

func busy(worker: int) -> bool:
	return _latest.get(worker,0) in _pending

# The auto-agriculture planner cannot take a cell reserved by a manual order.
func reserved_cell(cell: Vector3i) -> bool:
	for id in _pending:
		if _orders[id]["cell"] == cell:
			return true
	return false

func _init(farm: RefCounted, actors: RefCounted, bases: RefCounted) -> void:
	_farm = weakref(farm)
	_actors = actors
	_bases = bases

func enroll(base: int, worker: int) -> bool:
	if not _bases.can_access_stock(base) or not _bases.worker_inside(base,worker):
		return false
	if worker not in _actors.active_ids() or _members.has(worker):
		return false
	_members[worker] = base
	return true

# Initial independent membership shares exactly the same board as player groups.
func enroll_independent(base: int,worker: int) -> bool:
	if not _bases.is_independent(base) or not _bases.worker_inside(base,worker) or _members.has(worker):
		return false
	_members[worker] = base
	return true

# Atomic independent transfer: no intermediate outsider, no partial family.
# The social planner owns consent; the board rechecks physical authorization.
func transfer_independent(origin: int,destination: int,workers: Array) -> bool:
	if origin==destination or not _bases.is_independent(origin) or not _bases.is_independent(destination) or workers.size()<1 or workers.size()>2:
		return false
	var seen := {}
	for id in workers:
		if seen.has(id) or member_base(id)!=origin or id==_bases.founding_actor(origin) or busy(id) or id not in _actors.active_ids() or not _bases.worker_inside(destination,id):
			return false
		seen[id]=true
	for id in workers:
		_members[id]=destination
	return true

func leave(worker: int) -> bool:
	if not _members.erase(worker):
		return false
	for id in _pending.duplicate():
		if _orders[id]["worker"] == worker:
			_finish(id,"invalid")
	return true

func view(id: int) -> Dictionary:
	return _orders.get(id,{}).duplicate(true)

func assign(id: int, base: int, worker: int, cell: Vector3i, seed_id: String) -> Dictionary:
	if _orders.has(id):
		var prior: Dictionary = _orders[id]
		if prior["base"] == base and prior["worker"] == worker and prior["cell"] == cell and prior["seed"] == seed_id:
			return view(id)
		return {}
	var farm: RefCounted = _farm.get_ref()
	if farm == null or id != _orders.size()+1 or id > MAX_ORDERS or Crops.definition(seed_id).is_empty():
		return {}
	if _members.get(worker) != base or not _bases.can_access_stock(base) or not _bases.worker_inside(base,worker):
		return {}
	if worker not in _actors.active_ids() or not farm._worker_target(base,cell):
		return {}
	for other in _pending:
		if _orders[other]["worker"] == worker or _orders[other]["cell"] == cell:
			return {}
	_orders[id] = {"id":id,"base":base,"worker":worker,"cell":cell,"seed":seed_id,"state":"assigned"}
	_latest[worker] = id
	_pending.append(id)
	return view(id)

func is_current(row: Dictionary) -> bool:
	var id: int = row.get("id",0)
	return id in _pending and is_same(row,_orders[id]) and _members.get(row["worker"]) == row["base"]

func _finish(id: int, state: String) -> void:
	_orders[id]["state"] = state
	_pending.erase(id)
	_routes.erase(id)

func cancel(id: int) -> bool:
	if id not in _pending or not _bases.can_access_stock(_orders[id]["base"]):
		return false
	_finish(id,"cancelled")
	return true

# The caller supplies neither actor coordinates nor a successful action flag.
# The synchronous commit is ordered by accepted ID. At most one physical step per worker.
func advance(step_due: bool = true) -> void:
	var farm: RefCounted = _farm.get_ref()
	if farm == null or not farm._aligned():
		return
	for worker in _members.keys():
		var actor: Dictionary = _actors.actor_view(worker)
		if actor.is_empty() or actor["state"] in [Registry.State.DEAD,Registry.State.TRANSFORMED] or not _bases.base_view(_members[worker]).get("claimed",false):
			leave(worker)
	if _pending.is_empty():
		return
	var active: Array = _actors.active_ids() if step_due else []
	for id in _pending.duplicate():
		var row: Dictionary = _orders[id]
		var worker: int = row["worker"]
		if not farm._worker_target(row["base"],row["cell"]):
			_finish(id,"invalid")
		elif not step_due:
			continue
		elif worker not in active:
			_routes.erase(id)
			row["state"] = "inactive"
		elif _actors.actor_view(worker)["state"] == Registry.State.FLEE:
			_routes.erase(id)
			row["state"] = "threat"
		else:
			var state: String = farm._commit_order(self,row)
			if state == "access":
				if not _routes.has(id):
					_routes[id] = Route.new()
				var bounds: Rect2i = _bases.base_view(row["base"])["bounds"]
				state = _routes[id].approach(_actors,farm._site,bounds,worker,row["cell"])
			else:
				_routes.erase(id)
			if state in ["done","invalid"]:
				_finish(id,state)
			else:
				row["state"] = state

# Stable disk vocabulary. Append only; route queues are intentionally transient.
const STATES := ["assigned","inactive","threat","access","capacity","materials","planning","walking","blocked","outside","paused","done","invalid","cancelled"]
const TERMINAL := ["done","invalid","cancelled"]

func snapshot() -> Dictionary:
	var ids := _members.keys()
	ids.sort()
	var members := []
	for worker in ids:
		members.append({"worker":worker,"base":_members[worker]})
	var orders := []
	for id in range(1,_orders.size()+1):
		orders.append(view(id))
	return {"members":members,"orders":orders}

# Only populate a fresh board during whole-world reconstruction.
func restore_new(data: Dictionary) -> bool:
	if not _orders.is_empty() or not _members.is_empty() or data.size() != 2:
		return false
	if typeof(data.get("members")) != TYPE_ARRAY or typeof(data.get("orders")) != TYPE_ARRAY:
		return false
	if data["members"].size() > Registry.MAX_ENTITIES or data["orders"].size() > MAX_ORDERS:
		return false
	var farm: RefCounted = _farm.get_ref()
	if farm == null:
		return false
	var members := {}
	var last := 0
	for row in data["members"]:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("worker")) != TYPE_INT or typeof(row.get("base")) != TYPE_INT:
			return false
		var worker: int = row["worker"]
		if worker <= last or worker == _actors.player_id() or not _bases.base_view(row["base"]).get("claimed",false):
			return false
		var actor: Dictionary = _actors.actor_view(worker)
		if actor.is_empty() or actor["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			return false
		members[worker] = row["base"]
		last = worker
	var orders := {}
	var pending: Array[int] = []
	var busy := {}
	var reserved := {}
	for row in data["orders"]:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 6:
			return false
		for key in ["id","base","worker"]:
			if typeof(row.get(key)) != TYPE_INT:
				return false
		if typeof(row.get("cell")) != TYPE_VECTOR3I or typeof(row.get("state")) != TYPE_STRING or typeof(row.get("seed")) != TYPE_STRING:
			return false
		if row["id"] != orders.size()+1 or row["state"] not in STATES or Crops.definition(row["seed"]).is_empty():
			return false
		var worker: int = row["worker"]
		var cell: Vector3i = row["cell"]
		if worker == _actors.player_id() or _actors.actor_view(worker).is_empty() or row["base"] <= 0 or _bases.base_at(cell) != row["base"]:
			return false
		if row["state"] not in TERMINAL:
			if members.get(worker) != row["base"] or busy.has(worker) or reserved.has(cell):
				return false
			if not farm._worker_target(row["base"],cell):
				return false
			busy[worker] = true
			reserved[cell] = true
			pending.append(row["id"])
		orders[row["id"]] = row.duplicate(true)
	_members = members
	for row in data["orders"]:
		_latest[row["worker"]] = row["id"]
	_orders = orders
	_pending = pending
	return true

func has_data() -> bool:
	return not _members.is_empty() or not _orders.is_empty()
