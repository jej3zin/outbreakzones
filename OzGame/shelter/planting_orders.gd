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
var _routes := {}
var _pending: Array[int] = []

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
func advance() -> void:
	var farm: RefCounted = _farm.get_ref()
	if farm == null or not farm._aligned():
		return
	for worker in _members.keys():
		var actor: Dictionary = _actors.actor_view(worker)
		if actor.is_empty() or actor["state"] in [Registry.State.DEAD,Registry.State.TRANSFORMED] or not _bases.base_view(_members[worker]).get("claimed",false):
			leave(worker)
	var active: Array = _actors.active_ids()
	for id in _pending.duplicate():
		var row: Dictionary = _orders[id]
		var worker: int = row["worker"]
		if not farm._worker_target(row["base"],row["cell"]):
			_finish(id,"invalid")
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
