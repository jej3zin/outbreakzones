extends RefCounted
## DEV static resource containers and one player-owned pack.
## Setup is trusted and sealed before commands. Gameplay cannot mint resources.
const Foods = preload("res://survival/food_catalog.gd")
const Inventory = preload("res://survival/inventory.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
const MAX_CONTAINERS: int = 64
const ACCESS_RANGE: int = 32
var _registry: RefCounted
var _owner: int = 0
var _pack: RefCounted
var _containers: Dictionary = {}
var _sealed: bool = false
var _next_id: int = 1

func configure(actors: RefCounted, mass_limit: Variant, volume_limit: Variant, food_profile: bool = false, thermal: bool = false) -> bool:
	if _registry != null or not actors is Registry:
		return false
	var owner: int = actors.player_id()
	var player: Dictionary = actors.actor_view(owner)
	if owner <= 0 or player.is_empty() or player["state"] != Registry.State.ROUTINE:
		return false
	var pack = Inventory.new()
	if not pack.configure(mass_limit, volume_limit,food_profile,thermal):
		return false
	_registry = actors
	_owner = owner
	_pack = pack
	return true

func seed_container(pixel: Vector2i, floor: int, mass_limit: Variant, volume_limit: Variant, contents: Dictionary) -> int:
	if _registry == null or _sealed or _containers.size() >= MAX_CONTAINERS or not Sense.valid_position(pixel, floor):
		return 0
	var inventory = Inventory.new()
	if not inventory.configure(mass_limit, volume_limit,_pack.uses_food_profile(),_pack.uses_thermal_profile()):
		return 0
	if not contents.is_empty():
		for id in contents:
			if typeof(id) != TYPE_STRING or typeof(contents[id]) != TYPE_INT or contents[id] <= 0:
				return 0
		if not inventory.apply(contents):
			return 0
	var id: int = _next_id
	_containers[id] = {"pixel": pixel, "floor": floor, "inventory": inventory}
	_next_id += 1
	return id

func seal() -> bool:
	if _registry == null or _sealed:
		return false
	_sealed = true
	return true

func can_access(actor_id: int, container_id: int) -> bool:
	# Position and floor are read from the authoritative actor registry, not the caller.
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner or not _containers.has(container_id):
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	var record: Dictionary = _containers[container_id]
	return _registry.can_sense(actor["pixel"], actor["floor"], record["pixel"], record["floor"], ACCESS_RANGE)

func take(actor_id: int, container_id: int, item_id: String, amount: Variant) -> bool:
	if not can_access(actor_id, container_id):
		return false
	return _containers[container_id]["inventory"].transfer_to(_pack, item_id, amount)

func deposit(actor_id: int, container_id: int, item_id: String, amount: Variant) -> bool:
	if not can_access(actor_id, container_id):
		return false
	return _pack.transfer_to(_containers[container_id]["inventory"], item_id, amount)

func pack_view(actor_id: int) -> Dictionary:
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner:
		return {}
	return _pack.snapshot()

func container_view(actor_id: int, container_id: int) -> Dictionary:
	if not can_access(actor_id, container_id):
		return {}
	return _containers[container_id]["inventory"].snapshot()

func snapshot() -> Dictionary:
	# Internal persistence projection only; not a player-facing enumeration.
	if not _sealed:
		return {}
	var rows: Array = []
	var ids: Array = _containers.keys()
	ids.sort()
	for id in ids:
		var record: Dictionary = _containers[id]
		rows.append({"id": id, "pixel": record["pixel"], "floor": record["floor"], "inventory": record["inventory"].snapshot()})
	return {"schema": 1, "owner": _owner, "pack": _pack.snapshot(), "containers": rows}

func owns_registry(actors: RefCounted) -> bool:
	return _sealed and _registry == actors

func consume_supply(actor_id: int, item_id: String) -> bool:
	# Internal transaction for Survival domain commands; not exposed to UI.
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner:
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	if not Foods.RELIEF.has(item_id) and item_id != "water" and item_id != "bandage":
		return false
	var changes: Dictionary = {}
	changes[item_id] = -1
	return _pack.apply(changes)

# Trusted loader: stage all inventories against the existing sealed topology.
# The supplied topology and capacity policy must come from trusted world setup.
func restore(data: Dictionary) -> bool:
	if not _sealed or data.size() != 4 or typeof(data.get("schema")) != TYPE_INT or data["schema"] != 1:
		return false
	if typeof(data.get("owner")) != TYPE_INT or data["owner"] != _owner or _registry.player_id() != _owner:
		return false
	if typeof(data.get("pack")) != TYPE_DICTIONARY or typeof(data.get("containers")) != TYPE_ARRAY:
		return false
	var rows: Array = data["containers"]
	if rows.size() != _containers.size():
		return false
	var pack_policy: Dictionary = _pack.snapshot()
	var staged_pack = Inventory.new()
	if not staged_pack.configure(pack_policy["mass_limit_g"],pack_policy["volume_limit_ml"],_pack.uses_food_profile(),_pack.uses_thermal_profile()) or not staged_pack.restore(data["pack"]):
		return false
	var staged: Dictionary = {}
	var ids: Array = _containers.keys()
	ids.sort()
	for i in range(ids.size()):
		var row: Variant = rows[i]
		var id: int = ids[i]
		if typeof(row) != TYPE_DICTIONARY or row.size() != 4 or typeof(row.get("id")) != TYPE_INT or row["id"] != id:
			return false
		var existing: Dictionary = _containers[id]
		if typeof(row.get("pixel")) != TYPE_VECTOR2I or row["pixel"] != existing["pixel"] or typeof(row.get("floor")) != TYPE_INT or row["floor"] != existing["floor"]:
			return false
		if typeof(row.get("inventory")) != TYPE_DICTIONARY:
			return false
		var policy: Dictionary = existing["inventory"].snapshot()
		var inventory = Inventory.new()
		if not inventory.configure(policy["mass_limit_g"],policy["volume_limit_ml"],_pack.uses_food_profile(),_pack.uses_thermal_profile()) or not inventory.restore(row["inventory"]):
			return false
		staged[id] = {"pixel":existing["pixel"],"floor":existing["floor"],"inventory":inventory}
	_pack = staged_pack
	_containers = staged
	return true

# Make an independent sealed candidate with the same immutable topology.
func empty_candidate() -> RefCounted:
	if not _sealed:
		return null
	var result = get_script().new()
	var pack_policy: Dictionary = _pack.snapshot()
	if not result.configure(_registry,pack_policy["mass_limit_g"],pack_policy["volume_limit_ml"],_pack.uses_food_profile(),_pack.uses_thermal_profile()):
		return null
	var ids: Array = _containers.keys()
	ids.sort()
	for id in ids:
		var row: Dictionary = _containers[id]
		var policy: Dictionary = row["inventory"].snapshot()
		if result.seed_container(row["pixel"],row["floor"],policy["mass_limit_g"],policy["volume_limit_ml"],{}) != id:
			return null
	if not result.seal():
		return null
	return result

# Detached presentation projection, never a resource or interaction authority.
func visual_sources(floor: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _sealed:
		return result
	var ids: Array = _containers.keys()
	ids.sort()
	for id in ids:
		var row: Dictionary = _containers[id]
		if row["floor"] != floor:
			continue
		var counts: Dictionary = row["inventory"].snapshot()["counts"]
		if counts.is_empty():
			continue
		result.append({"id":id,"pixel":row["pixel"],"counts":counts,"accessible":can_access(_owner,id)})
	return result

# Internal Shelter transaction. Only the trusted placement adapter calls this
# after checking geometry, range and occupancy; never expose to UI.
func build_structure(actor_id: int, construction: RefCounted, cell: Vector3i, kind: String) -> bool:
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner:
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	if construction == null or construction.get_script() != preload("res://shelter/construction.gd"):
		return false
	return construction.build(_pack, cell, kind)

# Internal transaction: caller has already validated Shelter geometry and range.
func repair_structure(actor_id: int, construction: RefCounted, cell: Vector3i) -> bool:
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner:
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	if construction == null or construction.get_script() != preload("res://shelter/construction.gd"):
		return false
	return construction.repair(_pack,cell)

# Internal maintenance adapter transaction, after territorial and clock checks.
# No pack reference leaves this authority and neither side can mint quantities.
func transfer_base_stock(actor_id: int, stock: RefCounted, item_id: String, amount: Variant, deposit_to_base: bool) -> bool:
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner or not stock is Inventory:
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	if deposit_to_base:
		return _pack.transfer_to(stock,item_id,amount)
	return stock.transfer_to(_pack,item_id,amount)

# Internal transaction; caller has checked territory and physical reach.
func reinforce_structure(actor_id: int, construction: RefCounted, cell: Vector3i) -> bool:
	if not _sealed or actor_id != _owner or _registry.player_id() != _owner:
		return false
	var actor: Dictionary = _registry.actor_view(actor_id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	if construction == null or construction.get_script() != preload("res://shelter/construction.gd"):
		return false
	return construction.reinforce(_pack,cell)

func uses_food_profile() -> bool:
	return _pack != null and _pack.uses_food_profile()

func _settle_food_day() -> void:
	_pack._settle_food_day()
	for row in _containers.values():
		row["inventory"]._settle_food_day()

func uses_thermal_profile() -> bool:
	return _pack != null and _pack.uses_thermal_profile()

func _settle_food_slot() -> void:
	_pack._settle_food_slot()
	for row in _containers.values():
		row["inventory"]._settle_food_slot()

## NPCs perceive only nearby visible static caches. No player pack access.
const Rations = preload("res://survival/ration_policy.gd")
const NPC_DISCOVERY_RANGE: int = 192

func npc_ration_sources(worker: int,category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _sealed or worker == _owner or worker not in _registry.active_ids():
		return result
	var actor: Dictionary = _registry.actor_view(worker)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0:
		return result
	var ids: Array = _containers.keys()
	ids.sort()
	for id in ids:
		var row: Dictionary = _containers[id]
		if actor["floor"] != row["floor"] or (Vector2i(actor["pixel"])-Vector2i(row["pixel"])).length_squared() > NPC_DISCOVERY_RANGE*NPC_DISCOVERY_RANGE:
			continue
		var item := Rations.select(row["inventory"].snapshot(),category)
		if item.is_empty() or not _registry.can_sense(actor["pixel"],actor["floor"],row["pixel"],row["floor"],NPC_DISCOVERY_RANGE):
			continue
		result.append({"source":id,"pixel":row["pixel"],"item":item,"floor":row["floor"]})
	var origin: Vector2i = actor["pixel"]
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var da: int = (a["pixel"]-origin).length_squared()
		var db: int = (b["pixel"]-origin).length_squared()
		return da < db or (da == db and a["source"] < b["source"]))
	return result

func consume_npc_ration(worker: int,source: int,item: String) -> bool:
	if not _sealed or worker == _owner or worker not in _registry.active_ids() or not _containers.has(source):
		return false
	var actor: Dictionary = _registry.actor_view(worker)
	var row: Dictionary = _containers[source]
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0 or not _registry.can_sense(actor["pixel"],actor["floor"],row["pixel"],row["floor"],ACCESS_RANGE):
		return false
	var stock: RefCounted = row["inventory"]
	return Rations.can_take(stock.snapshot(),item) and stock.apply({item:-1})

## Medical supplies are independently consumable, including the last bandage
## (emergency DEV policy). Discovery and debit use the same physical checks.
func npc_bandage_sources(worker: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _sealed or worker == _owner or worker not in _registry.active_ids():
		return result
	var actor: Dictionary = _registry.actor_view(worker)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0:
		return result
	var origin: Vector2i = actor["pixel"]
	for id in _containers:
		var row: Dictionary = _containers[id]
		if row["floor"] != 0 or origin.distance_squared_to(row["pixel"]) > NPC_DISCOVERY_RANGE*NPC_DISCOVERY_RANGE:
			continue
		if row["inventory"].snapshot()["counts"].get("bandage",0) > 0 and _registry.can_sense(origin,0,row["pixel"],0,NPC_DISCOVERY_RANGE):
			result.append({"source":id,"pixel":row["pixel"],"item":"bandage"})
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var da: int = origin.distance_squared_to(a["pixel"])
		var db: int = origin.distance_squared_to(b["pixel"])
		return da < db or (da == db and a["source"] < b["source"]))
	return result

func consume_npc_bandage(worker: int,source: int) -> bool:
	if not _sealed or worker == _owner or worker not in _registry.active_ids() or not _containers.has(source):
		return false
	var actor: Dictionary = _registry.actor_view(worker)
	var row: Dictionary = _containers[source]
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0 or not _registry.can_sense(actor["pixel"],0,row["pixel"],row["floor"],ACCESS_RANGE):
		return false
	return row["inventory"].apply({"bandage":-1})

## R6c: only shelf-stable items can enter a one-unit NPC cargo record.
## Perishable lots are excluded until carriers participate in thermal settlement.
const COMMUNITY_ITEMS: Array[String] = ["water","food","bandage","wood","stone","scrap","cloth","seed","seed_carrot","seed_corn"]

func npc_supply_source_exists(source: int) -> bool:
	return _sealed and _containers.has(source) and _containers[source]["floor"]==0

func _supply_worker_streamed(worker: int,remote: bool) -> bool:
	return _registry.outside_active_region(worker) if remote else worker in _registry.active_ids()

func npc_supply_sources(worker: int,items: Array[String],remote: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _sealed or worker == _owner or not _supply_worker_streamed(worker,remote) or items.is_empty():
		return result
	var actor: Dictionary = _registry.actor_view(worker)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0:
		return result
	var origin: Vector2i = actor["pixel"]
	for id in _containers:
		var row: Dictionary = _containers[id]
		if (remote and Terrain.chunk_at(Vector2(row["pixel"])) != actor["chunk"]) or row["floor"] != 0 or origin.distance_squared_to(row["pixel"]) > NPC_DISCOVERY_RANGE*NPC_DISCOVERY_RANGE or not _registry.can_sense(origin,0,row["pixel"],0,NPC_DISCOVERY_RANGE):
			continue
		var counts: Dictionary = row["inventory"].snapshot()["counts"]
		for item in items:
			if item in COMMUNITY_ITEMS and counts.get(item,0)>0:
				result.append({"source":id,"pixel":row["pixel"],"item":item})
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ia: int = items.find(a["item"])
		var ib: int = items.find(b["item"])
		if ia != ib:
			return ia < ib
		var da: int = origin.distance_squared_to(a["pixel"])
		var db: int = origin.distance_squared_to(b["pixel"])
		return da < db or (da == db and a["source"] < b["source"]))
	return result

# Internal authority, after maintenance verifies the resident, policy,
# territorial permission, single cargo slot and destination capacity.
func take_npc_supply(worker: int, source: int, item: String,remote: bool = false) -> bool:
	if not npc_supply_source_exists(source) or item not in COMMUNITY_ITEMS or worker == _owner or not _supply_worker_streamed(worker,remote):
		return false
	var actor: Dictionary = _registry.actor_view(worker)
	var row: Dictionary = _containers[source]
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0 or (remote and Terrain.chunk_at(Vector2(row["pixel"])) != actor["chunk"]) or not _registry.can_sense(actor["pixel"],0,row["pixel"],0,ACCESS_RANGE):
		return false
	return row["inventory"].apply({item:-1})

func npc_scout_sources(worker: int) -> Array[Dictionary]:
	var seen: Array[Dictionary]=[]
	if not _sealed or worker==_owner or worker not in _registry.active_ids():
		return seen
	var actor: Dictionary=_registry.actor_view(worker)
	if actor.get("state")!=Registry.State.ROUTINE or actor.get("floor")!=0:
		return seen
	for id in _containers:
		var row: Dictionary=_containers[id]
		if row["floor"]!=0 or not _registry.can_sense(actor["pixel"],0,row["pixel"],0,NPC_DISCOVERY_RANGE):
			continue
		var mask:=0
		var counts: Dictionary=row["inventory"].snapshot()["counts"]
		for index in range(COMMUNITY_ITEMS.size()):
			if counts.get(COMMUNITY_ITEMS[index],0)>0:
				mask|=1<<index
		seen.append({"source":id,"pixel":row["pixel"],"mask":mask})
	return seen

# Persistence verifies source identity and stationary geometry, never current
# inventory. A memory may legitimately describe an outdated observation.
func npc_supply_position_matches(source: int,pixel: Vector2i) -> bool:
	return npc_supply_source_exists(source) and _containers[source]["pixel"]==pixel
