extends RefCounted
## H05c1: stock conservation and deterministic upkeep; no scene or disk activation.
const Foods = preload("res://survival/food_catalog.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Placement = preload("res://shelter/placement.gd")
const Construction = preload("res://shelter/construction.gd")
const Inventory = preload("res://survival/inventory.gd")
const Containers = preload("res://survival/container_registry.gd")
const ScoutMemory = preload("res://shelter/scout_memory.gd")

# Provisional DEV policy, not final difficulty or simulated NPC labor.
const SCHEMA: int = 1
const STOCK_MASS: int = 75000
const STOCK_VOLUME: int = 100000
const ABANDONED_WEAR: int = 5
var _clock: RefCounted
var _actors: RefCounted
var _bases: RefCounted
var _site: RefCounted
var _supplies: RefCounted
var _stocks: Dictionary = {}
var _last_day: int = -1
var _seed_catalog: bool = false
var _varieties: bool = false

func configure(clock: RefCounted, actors: RefCounted, bases: RefCounted, site: RefCounted, supplies: RefCounted, seed_catalog: bool = false, varieties: bool = false) -> bool:
	if (varieties and not seed_catalog) or _clock != null or not clock is Clock or not actors is Registry or not bases is Bases or not site is Placement or not supplies is Containers:
		return false
	if not bases.owns_registry(actors) or not site.owns_registry(actors) or not supplies.owns_registry(actors) or (supplies.uses_food_profile() and not varieties):
		return false
	_clock = clock
	_actors = actors
	_bases = bases
	_site = site
	_supplies = supplies
	_seed_catalog = seed_catalog
	_varieties = varieties
	_last_day = clock.day_index()
	return true

func _new_stock() -> RefCounted:
	var stock = Inventory.new()
	stock.configure(STOCK_MASS,STOCK_VOLUME,_supplies.uses_food_profile(),_supplies.uses_thermal_profile(),_supplies.uses_thermal_profile())
	return stock

func _aligned() -> bool:
	return _clock != null and not _clock.is_paused() and _clock.day_index() == _last_day

func stock_view(id: int) -> Dictionary:
	if _clock == null or _bases.base_view(id).is_empty():
		return {}
	if _stocks.has(id):
		return _stocks[id].snapshot()
	return _new_stock().snapshot()

# Finite scenario endowment. A generation slot cannot be replayed on load.
func initialize_independent(base: int) -> bool:
	if not _aligned() or not _bases.is_independent(base) or _stocks.has(base) or _autonomy_initialized.has(base):
		return false
	var stock := _new_stock()
	if not stock.apply({"water":12,"food":12,"wood":4,"seed":3}):
		return false
	if not _bases.take_generation_slot(base):
		return false
	_stocks[base] = stock
	_set_autonomy(base,true)
	return true

func has_independent() -> bool:
	return _bases != null and _bases.has_independent()

func player_may_modify(cell: Variant) -> bool:
	return _bases.player_may_modify(cell)

func transfer(id: int, item: String, amount: Variant, deposit_to_base: Variant) -> bool:
	if not Crops.supports_item(item,_seed_catalog,_varieties) or not _aligned() or typeof(deposit_to_base) != TYPE_BOOL or not _bases.can_access_stock(id):
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		if not deposit_to_base:
			return false
		stock = _new_stock()
	if not _supplies.transfer_base_stock(_actors.player_id(),stock,item,amount,deposit_to_base):
		return false
	if stock.snapshot()["counts"].is_empty():
		_stocks.erase(id)
	else:
		_stocks[id] = stock
	return true

# Trusted day-boundary caller must use this INSTEAD of ordinary wear_days.
# Apply regular wear to unclaimed/claimed land, accelerated wear to abandoned
# claims. Repair only surviving claimed structures with >= one repair unit lost.
# Stable cell order is required when the stock cannot repair every structure.
func process_day() -> bool:
	if _clock == null or _clock.is_paused() or _clock.day_index() != _last_day+1:
		return false
	if _supplies.uses_food_profile() and not _supplies.uses_thermal_profile():
		for id in _stocks.keys():
			_stocks[id]._settle_food_day()
			if _stocks[id].snapshot()["counts"].is_empty():
				_stocks.erase(id)
	var cells: Array = _site.snapshot().keys()
	cells.sort_custom(func(a: Vector3i,b: Vector3i) -> bool:
		if a.z != b.z:
			return a.z < b.z
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x)
	for cell in cells:
		var id: int = _bases.base_at(cell)
		var base: Dictionary = _bases.base_view(id)
		var claimed: bool = not base.is_empty() and base["claimed"]
		var wear: int = ABANDONED_WEAR if not base.is_empty() and not claimed else Construction.DAILY_WEAR
		_site.wear_structure(cell,wear)
		if not claimed or not _stocks.has(id):
			continue
		var row: Dictionary = _site.structure_view(cell)
		if row.is_empty() or Construction.MAX_HP[row["kind"]]-row["hp"] < Construction.REPAIR_HP:
			continue
		var stock: RefCounted = _stocks[id]
		if _site.maintain_structure(stock,cell) and stock.snapshot()["counts"].is_empty():
			_stocks.erase(id)
	_last_day = _clock.day_index()
	return true

func snapshot() -> Dictionary:
	if _clock == null or _clock.day_index() != _last_day:
		return {}
	var rows: Array = []
	var ids: Array = _stocks.keys()
	ids.sort()
	for id in ids:
		rows.append({"id":id,"inventory":_stocks[id].snapshot()})
	return {"schema":SCHEMA,"day":_last_day,"stocks":rows}

# Stage all stock inventories against restored territorial identities and clock.
# Empty legacy state is supplied by the future composite checkpoint migration.
func restore(state: Dictionary) -> bool:
	if _clock == null or state.size() != 3 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA:
		return false
	if typeof(state.get("day")) != TYPE_INT or state["day"] != _clock.day_index() or typeof(state.get("stocks")) != TYPE_ARRAY:
		return false
	var rows: Array = state["stocks"]
	if rows.size() > Bases.MAX_BASES:
		return false
	var candidate: Dictionary = {}
	var previous: int = 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 2 or typeof(row.get("id")) != TYPE_INT or typeof(row.get("inventory")) != TYPE_DICTIONARY:
			return false
		var id: int = row["id"]
		if id <= previous or _bases.base_view(id).is_empty():
			return false
		var stock = _new_stock()
		if not stock.restore(row["inventory"]) or stock.snapshot()["counts"].is_empty():
			return false
		for item in stock.snapshot()["counts"]:
			if not Crops.supports_item(item,_seed_catalog,_varieties):
				return false
		candidate[id] = stock
		previous = id
	_stocks = candidate
	_worker_repair_bases.clear()
	_supply_marks.clear()
	_supply_cargo.clear()
	_autonomy_initialized.clear()
	_scout_bases.clear()
	_scout_memory.clear()
	_expeditions.clear()
	_last_day = state["day"]
	return true

# Identity checks for the one live scheduler and composite checkpoint.
func owns_runtime(clock: RefCounted, actors: RefCounted, site: RefCounted) -> bool:
	return _clock != null and _clock == clock and _actors == actors and _site == site

func owns_territory(bases: RefCounted) -> bool:
	return _bases != null and _bases == bases

func synchronized_with_clock() -> bool:
	return _clock != null and _clock.day_index() == _last_day

# Internal infrastructure transaction: costs are positive quantities from a
# trusted recipe, never player-supplied credits. Same bounded base stock.
func consume_base_materials(id: int, costs: Dictionary) -> bool:
	return _aligned() and _bases.can_access_stock(id) and _debit(id,costs)

func _worker_target(id: int, cell: Vector3i) -> bool:
	return synchronized_with_clock() and _bases.base_at(cell) == id and _site.crop_cell_available(_supplies,cell) and not _site.crop_occupied(cell)

# Shared interaction gate: physical and coarse worker paths are mutually exclusive.
func _worker_location(id: int,worker: int,remote: bool = false) -> bool:
	if not _bases.worker_inside(id,worker):
		return false
	if remote:
		return _bases.is_independent(id) and _repair_member(id,worker) and _actors.outside_active_region(worker)
	return worker in _actors.active_ids()

func _worker_can_plant(id: int, cell: Vector3i, worker: int, remote: bool = false) -> bool:
	return _worker_target(id,cell) and _worker_location(id,worker,remote) and _site._can_place_as(_supplies,cell,worker)

func _debit(id: int, costs: Dictionary) -> bool:
	if not _stocks.has(id) or costs.is_empty():
		return false
	var delta: Dictionary = {}
	for item in costs:
		if typeof(item) != TYPE_STRING or not Crops.supports_item(item,_seed_catalog,_varieties) or typeof(costs[item]) != TYPE_INT or costs[item] <= 0 or costs[item] > Inventory.MAX_DELTA:
			return false
		delta[item] = -int(costs[item])
	var stock: RefCounted = _stocks[id]
	if not stock.apply(delta):
		return false
	if stock.snapshot()["counts"].is_empty():
		_stocks.erase(id)
	return true

func owns_power_scope(clock: RefCounted, bases: RefCounted) -> bool:
	return _clock != null and _clock == clock and _bases == bases

# Internal agriculture adapter. The live command layer must never expose
# the production credit directly; only a validated mature plot can call it.
const CROP_HARVEST_FOOD: int = 3
const CROP_HARVEST_SEEDS: int = 2

func crop_cell_available(cell: Variant) -> bool:
	return _clock != null and _site.crop_cell_available(_supplies,cell)

func can_work_crop(id: int, cell: Variant, planting: bool) -> bool:
	return _aligned() and typeof(cell) == TYPE_VECTOR3I and _bases.base_at(cell) == id and _bases.can_access_stock(id) and _site.can_tend_crop(_supplies,cell,planting)

func _crop_yield(seed_id: String) -> Dictionary:
	var crop: Dictionary = Crops.definition(seed_id)
	if crop.is_empty() or (seed_id != "seed" and not _varieties):
		return {}
	var food_id: String = "food"
	if _supplies.uses_food_profile():
		food_id = "food_fresh"
		if seed_id == "seed_carrot":
			food_id = "food_carrot"
		elif seed_id == "seed_corn":
			food_id = "food_corn"
	var items: Dictionary = {food_id:crop["food"]}
	if _seed_catalog:
		items[seed_id] = crop["seeds"]
	return items

func _can_store_crop(id: int,seed_id: String) -> bool:
	var items := _crop_yield(seed_id)
	if items.is_empty():
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		stock = _new_stock()
	return not stock._candidate(items).is_empty()

# Only the farm's validated player/worker harvest paths call this credit.
func _credit_crop_harvest(id: int,seed_id: String) -> bool:
	var items := _crop_yield(seed_id)
	if items.is_empty():
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		stock = _new_stock()
	if not stock.apply(items):
		return false
	_stocks[id] = stock
	return true

func _store_crop_harvest(id: int, cell: Vector3i, seed_id: String = "seed") -> bool:
	return can_work_crop(id,cell,false) and _credit_crop_harvest(id,seed_id)

func _worker_can_tend(id: int,cell: Vector3i,worker: int,remote: bool = false) -> bool:
	if not _aligned() or _bases.base_at(cell) != id or not _worker_location(id,worker,remote) or not _site.crop_cell_available(_supplies,cell):
		return false
	return _site._can_interact(_actors.actor_view(worker),cell)

func _store_worker_crop_harvest(id: int,cell: Vector3i,worker: int,seed_id: String,remote: bool = false) -> bool:
	return _worker_can_tend(id,cell,worker,remote) and _credit_crop_harvest(id,seed_id)

func uses_seed_catalog() -> bool:
	return _seed_catalog

func uses_crop_varieties() -> bool:
	return _varieties

# Fictional DEV preservation recipe: consume two fresh portions and one
# wood, create a single preserved portion in the same transaction.
func preserve_food(id: int,item: String) -> bool:
	if not _aligned() or not _supplies.uses_food_profile() or item not in Foods.FRESH or not _bases.can_access_stock(id) or not _stocks.has(id):
		return false
	return _stocks[id].apply({item:-2,"wood":-1,"food_dried":1})

func uses_thermal_profile() -> bool:
	return _supplies != null and _supplies.uses_thermal_profile()

# Called once by the authoritative slot solver, after real power allocation.
# Even food in unpowered and abandoned bases ages normally.
func _settle_thermal_slot(cold_bases: Dictionary) -> void:
	if not uses_thermal_profile():
		return
	for id in _stocks.keys():
		_stocks[id]._settle_food_slot(cold_bases.has(id))
		if _stocks[id].snapshot()["counts"].is_empty():
			_stocks.erase(id)

# Trusted completed-treatment adapter. The farm retains the pending batch
# until this bounded local inventory transaction succeeds.
func _store_treated_water(id: int) -> bool:
	if not _aligned() or not uses_thermal_profile() or not _bases.can_access_stock(id):
		return false
	var stock: RefCounted = _stocks.get(id)
	if stock == null:
		stock = _new_stock()
	if not stock.apply({"water":1}):
		return false
	_stocks[id] = stock
	return true

## C02c R3: stock has a deterministic accessible interaction point. The
## claim still owns the same abstract inventory; no new inventory is created.
const Rations = preload("res://survival/ration_policy.gd")
const RationRoute = preload("res://shelter/ration_route.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")

func ration_point(base: int) -> Dictionary:
	var claim: Dictionary = _bases.base_view(base)
	if not claim.get("claimed",false):
		return {}
	var bounds: Rect2i = claim["bounds"]
	var center: Vector2i = bounds.get_center()*Terrain.TILE_SIZE + Vector2i.ONE*(Terrain.TILE_SIZE/2)
	if Movement.walkable(center,0) and not _site.blocked_at(center,0):
		return {"pixel":center}
	var best: int = 2147483647
	var chosen := {}
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var pixel := Vector2i(x,y)*Terrain.TILE_SIZE + Vector2i.ONE*(Terrain.TILE_SIZE/2)
			var distance: int = (pixel-center).length_squared()
			if distance < best and Movement.walkable(pixel,0) and not _site.blocked_at(pixel,0):
				best = distance
				chosen = {"pixel":pixel}
	return chosen

func _forage_actor(base: int,worker: int,remote: bool = false) -> bool:
	if not _aligned() or worker == _actors.player_id():
		return false
	if remote:
		if not _bases.is_independent(base) or not _repair_member(base,worker) or not _actors.outside_active_region(worker):
			return false
	elif worker not in _actors.active_ids():
		return false
	var claim: Dictionary = _bases.base_view(base)
	var actor: Dictionary = _actors.actor_view(worker)
	if not claim.get("claimed",false) or actor.is_empty() or actor["state"] != Registry.State.ROUTINE or actor["floor"] != 0:
		return false
	var bounds: Rect2i = RationRoute.bounds_pixels(claim["bounds"]).grow(_travel_margin(base,worker))
	var owner: int = _bases.base_at(RationRoute.cell(actor["pixel"]))
	return bounds.has_point(actor["pixel"]) and (owner == 0 or owner == base)

func ration_sources(base: int,worker: int,category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _forage_actor(base,worker):
		return result
	var claim: Dictionary = _bases.base_view(base)
	var limit: Rect2i = RationRoute.bounds_pixels(claim["bounds"]).grow(_travel_margin(base,worker))
	if _stocks.has(base):
		var item := Rations.select(stock_view(base),category)
		if not item.is_empty():
			var point := ration_point(base)
			if not point.is_empty():
				result.append({"source":0,"pixel":point["pixel"],"item":item})
	for row in _supplies.npc_ration_sources(worker,category):
		var owner: int = _bases.base_at(RationRoute.cell(row["pixel"]))
		if limit.has_point(row["pixel"]) and (owner == 0 or owner == base):
			result.append(row)
	return result

func ration_return_target(base: int,worker: int) -> Dictionary:
	if not _forage_actor(base,worker) or _bases.worker_inside(base,worker):
		return {}
	var point := ration_point(base)
	if point.is_empty():
		return {}
	return {"source":0,"pixel":point["pixel"]}

func ration_route(base: int,worker: int,target: Dictionary,remote: bool = false) -> Dictionary:
	if not _forage_actor(base,worker,remote):
		return {}
	return RationRoute.next_step(_site,_bases,base,_bases.base_view(base)["bounds"],_actors.actor_view(worker)["pixel"],target["pixel"],target["source"] == 0,RationRoute.ACCESS,false,_travel_margin(base,worker),_travel_region(base,worker,remote))

# Runtime-only navigation hints. No authority or save state resides here;
# every actual movement rechecks claim, active-region and site geometry.
var _migration_routes: Dictionary={}

# Migration is a walk through public ground and the two consenting claims.
# It never grants stock access or crosses an inactive region/third territory.
func migration_route(origin: int,destination: int,worker: int,returning: bool) -> Dictionary:
	if origin==destination or not _bases.is_independent(origin) or not _bases.is_independent(destination) or not _repair_member(origin,worker) or _actors.outside_active_region(worker):
		return {}
	var actor: Dictionary=_actors.actor_view(worker)
	if actor.get("state",-1)!=Registry.State.ROUTINE or actor["floor"]!=0:
		return {}
	var target_base:=origin if returning else destination
	var other:=destination if returning else origin
	var point:=ration_point(target_base)
	if point.is_empty():
		return {}
	var target_claim: Rect2i=_bases.base_view(target_base)["bounds"]
	var other_claim: Rect2i=_bases.base_view(other)["bounds"]
	var limit:=RationRoute.bounds_pixels(target_claim.merge(other_claim)).grow(RationRoute.FORAGE_MARGIN)
	var region:=_active_region()
	var pixel: Vector2i=actor["pixel"]
	# A consumed prefix is recognized from the actual current position;
	# a failed move, injury detour, changed direction or load replans.
	var cached: Dictionary=_migration_routes.get(worker,{})
	if cached.get("base")==target_base and cached.get("other")==other and cached.get("target")==point["pixel"]:
		var path: Array=cached["path"]
		if not path.is_empty() and pixel==path[0]:
			path.pop_front()
			cached["origin"]=pixel
		if pixel==cached["origin"] and not path.is_empty():
			var next: Vector2i=path[0]
			var delta: Vector2i=next-pixel
			if region.has_point(next) and RationRoute._allowed(next,limit,_bases,target_base,other) and not _scout_memory.risky(worker,next,_scout_now()) and _site.can_step(pixel,delta,0):
				return {"status":"walking","delta":delta}
	_migration_routes.erase(worker)
	var route:=RationRoute.next_step(_site,_bases,target_base,target_claim,pixel,point["pixel"],true,RationRoute.ACCESS,false,RationRoute.RETURN_MARGIN,region,other,limit)
	if route.get("status")=="walking":
		if _scout_memory.risky(worker,pixel+route["delta"],_scout_now()):
			return {}
		if route.has("path"):
			_migration_routes[worker]={"base":target_base,"other":other,"target":point["pixel"],"origin":pixel,"path":route["path"]}
	return route

# Bounded frontier sectors derived only from the resident's own claim.
# No foreign center is consulted; all other claims remain obstacles.
const SOCIAL_SURVEY_MARGIN := 896
const SOCIAL_SECTOR_OFFSETS := [Vector2i(640,544),Vector2i(768,0),Vector2i(640,-544),Vector2i(0,-768),Vector2i(-640,-544),Vector2i(-768,0),Vector2i(-640,544),Vector2i(0,768)]
var _survey_routes: Dictionary={}

func social_survey_route(base: int,worker: int,sector: int,returning: bool,directed: bool = false,reported: Vector2i = Vector2i.ZERO) -> Dictionary:
	if not _bases.is_independent(base) or not _repair_member(base,worker) or worker not in _actors.active_ids() or sector<0 or sector>=SOCIAL_SECTOR_OFFSETS.size():
		return {}
	var actor: Dictionary=_actors.actor_view(worker)
	if actor.get("state",-1)!=Registry.State.ROUTINE or actor["floor"]!=0:
		return {}
	var territory: Rect2i=_bases.base_view(base)["bounds"]
	var claim:=RationRoute.bounds_pixels(territory)
	var target: Vector2i=reported if directed else claim.get_center()+SOCIAL_SECTOR_OFFSETS[sector]
	if not returning and not directed:
		# Small deterministic adjustment around a generic frontier marker;
		# a blocked marker never requires stepping into a foreign claim.
		var marker:=target
		var found:=false
		for offset in [Vector2i.ZERO,Vector2i(8,0),Vector2i(-8,0),Vector2i(0,8),Vector2i(0,-8),Vector2i(16,0),Vector2i(-16,0),Vector2i(0,16),Vector2i(0,-16)]:
			var candidate: Vector2i=marker+offset
			if Movement.walkable(candidate,0) and not _site.blocked_at(candidate,0) and _bases.base_at(RationRoute.cell(candidate))==0:
				target=candidate
				found=true
				break
		if not found:
			return {}
	if returning:
		var home:=ration_point(base)
		if home.is_empty():
			return {}
		target=home["pixel"]
	var region:=_active_region()
	var limit:=claim.grow(SOCIAL_SURVEY_MARGIN).intersection(region)
	var pixel: Vector2i=actor["pixel"]
	if not RationRoute._allowed(pixel,limit,_bases,base) or not RationRoute._allowed(target,limit,_bases,base) or not Movement.walkable(target,0) or _site.blocked_at(target,0):
		return {}
	if not returning and (_bases.base_at(RationRoute.cell(target))!=0 or _scout_memory.risky(worker,target,_scout_now())):
		return {}
	var reach:=RationRoute.ACCESS if returning else 8
	if RationRoute._goal(_site,pixel,target,claim,returning,reach,not returning):
		_survey_routes.erase(worker)
		return {"status":"access"}
	var cached: Dictionary=_survey_routes.get(worker,{})
	if cached.get("base")==base and cached.get("target")==target and cached.get("returning")==returning:
		var path: Array=cached["path"]
		if not path.is_empty() and pixel==path[0]:
			path.pop_front()
			cached["origin"]=pixel
		if pixel==cached["origin"] and not path.is_empty():
			var next: Vector2i=path[0]
			var delta:=next-pixel
			if RationRoute._allowed(next,limit,_bases,base) and (not _scout_memory.risky(worker,next,_scout_now()) or (returning and _scout_memory.risky(worker,pixel,_scout_now()))) and _site.can_step(pixel,delta,0):
				return {"status":"walking","delta":delta}
	_survey_routes.erase(worker)
	var route:=RationRoute.next_step(_site,_bases,base,territory,pixel,target,returning,reach,not returning,RationRoute.RETURN_MARGIN,region,0,limit,true)
	# Near a narrow public corridor the 32px lattice may have no valid
	# node even though legal 8px steps exist. Refine without granting
	# any additional territory access.
	if route.is_empty() and (pixel-target).length_squared()<=128*128:
		route=RationRoute.next_step(_site,_bases,base,territory,pixel,target,returning,reach,not returning,RationRoute.RETURN_MARGIN,region,0,limit,false)
	if route.get("status")=="walking":
		if _scout_memory.risky(worker,pixel+route["delta"],_scout_now()) and (not returning or not _scout_memory.risky(worker,pixel,_scout_now())):
			return {}
		if route.has("path"):
			_survey_routes[worker]={"base":base,"target":target,"returning":returning,"origin":pixel,"path":route["path"]}
	return route

func consume_worker_ration(base: int,worker: int,item: String) -> bool:
	if not _forage_actor(base,worker) or not _bases.worker_inside(base,worker):
		return false
	var point := ration_point(base)
	if point.is_empty() or not _actors.can_sense(_actors.actor_view(worker)["pixel"],0,point["pixel"],0,RationRoute.ACCESS):
		return false
	return Rations.can_take(stock_view(base),item) and _debit(base,{item:1})

# Coarse work is conservative: only physically-at-home, genuinely outside
# the streamed region, with the same membership, inventory and ration recipe.
func remote_ration(base: int,worker: int,category: String) -> String:
	if not _aligned() or not _bases.is_independent(base) or not _repair_member(base,worker) or not _actors.outside_active_region(worker) or not _bases.worker_inside(base,worker):
		return ""
	if not _stocks.has(base):
		return ""
	var point := ration_point(base)
	if point.is_empty() or not _actors.can_sense(_actors.actor_view(worker)["pixel"],0,point["pixel"],0,RationRoute.ACCESS):
		return ""
	return Rations.select(stock_view(base),category)

func remote_home_route(base: int,worker: int) -> Dictionary:
	var point := ration_point(base)
	if point.is_empty():
		return {}
	return ration_route(base,worker,{"source":0,"pixel":point["pixel"]},true)

func worker_inside(base: int,worker: int) -> bool:
	return _bases.worker_inside(base,worker)

func is_independent(base: int) -> bool:
	return _bases != null and _bases.is_independent(base)

func consume_remote_ration(base: int,worker: int,category: String,item: String) -> bool:
	return not item.is_empty() and remote_ration(base,worker,category) == item and _debit(base,{item:1})

func consume_worker_cache(base: int,worker: int,source: int,item: String) -> bool:
	if not _forage_actor(base,worker):
		return false
	# Revalidate the visible source and territorial permission at debit.
	var category := "water" if item == "water" else "food"
	for row in ration_sources(base,worker,category):
		if row["source"] == source and row["item"] == item:
			return _supplies.consume_npc_ration(worker,source,item)
	return false

const RestPolicy = preload("res://shelter/npc_rest_policy.gd")

func rest_covered(base: int,worker: int) -> bool:
	if not _forage_actor(base,worker):
		return false
	var actor: Dictionary = _actors.actor_view(worker)
	return RestPolicy.covered(actor["pixel"],actor["floor"]) and not _site.blocked_at(actor["pixel"],actor["floor"])

func rest_route(base: int,worker: int,threat: bool) -> Dictionary:
	# Fleeing residents may seek physical cover, but are never eligible to
	# sleep or consume while fleeing. Check the same territory independently.
	if not _aligned() or worker == _actors.player_id() or worker not in _actors.active_ids():
		return {}
	var claim: Dictionary = _bases.base_view(base)
	var actor: Dictionary = _actors.actor_view(worker)
	if not claim.get("claimed",false) or actor.is_empty() or actor["floor"] != 0 or actor["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
		return {}
	if (actor["state"] == Registry.State.FLEE) != threat:
		return {}
	var bounds: Rect2i = claim["bounds"]
	var target := RestPolicy.cover_target(_site,_bases,base,bounds,actor["pixel"],threat,_travel_margin(base,worker))
	if target.is_empty():
		return {}
	return RationRoute.next_step(_site,_bases,base,bounds,actor["pixel"],target["pixel"],false,RestPolicy.WAYPOINT_REACH,false,_travel_margin(base,worker),_travel_region(base,worker))

## C02c R5b: both helper and patient must physically reach the same source.
## No personal NPC inventory, reservation, remote delivery or player pack debit.
const MEDICAL_REACH: int = 16
const MEDICAL_ALLY_REACH: int = 32

func medical_base_at(worker: int) -> int:
	var actor: Dictionary = _actors.actor_view(worker)
	if actor.is_empty() or actor["floor"] != 0:
		return -1
	var id: int = _bases.base_at(RationRoute.cell(actor["pixel"]))
	return id if id == 0 or _bases.base_view(id).get("claimed",false) else -1

func _medical_actor(base: int,worker: int) -> bool:
	if base > 0:
		return _forage_actor(base,worker)
	if base != 0 or not _aligned() or worker == _actors.player_id() or worker not in _actors.active_ids():
		return false
	var row: Dictionary = _actors.actor_view(worker)
	return row.get("state") == Registry.State.ROUTINE and row["floor"] == 0 and medical_base_at(worker) == 0

func medical_sources(base: int,worker: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _medical_actor(base,worker):
		return result
	var limit := Rect2i()
	if base > 0:
		limit = RationRoute.bounds_pixels(_bases.base_view(base)["bounds"]).grow(_travel_margin(base,worker))
		if stock_view(base).get("counts",{}).get("bandage",0) > 0:
			var point := ration_point(base)
			if not point.is_empty():
				result.append({"source":0,"pixel":point["pixel"],"item":"bandage"})
	for row in _supplies.npc_bandage_sources(worker):
		var owner: int = _bases.base_at(RationRoute.cell(row["pixel"]))
		if (owner == 0 or owner == base) and (base == 0 or limit.has_point(row["pixel"])):
			result.append(row)
	return result

func medical_access(base: int,worker: int,target: Dictionary) -> bool:
	if not _medical_actor(base,worker):
		return false
	if target["source"] == 0 and (base <= 0 or not _bases.worker_inside(base,worker)):
		return false
	var actor: Dictionary = _actors.actor_view(worker)
	return _actors.can_sense(actor["pixel"],0,target["pixel"],0,MEDICAL_REACH)

func medical_route(base: int,worker: int,target: Dictionary) -> Dictionary:
	if base <= 0 or not _medical_actor(base,worker):
		return {}
	return RationRoute.next_step(_site,_bases,base,_bases.base_view(base)["bounds"],_actors.actor_view(worker)["pixel"],target["pixel"],target["source"] == 0,MEDICAL_REACH,false,_travel_margin(base,worker),_travel_region(base,worker))

func consume_medical_bandage(base: int,helper: int,patient: int,target: Dictionary) -> bool:
	# Revalidate resource existence, actual access of both parties and LOS
	# on the same tick. The scheduler separately owns affiliation and danger.
	if target not in medical_sources(base,helper) or not medical_access(base,helper,target) or not medical_access(base,patient,target):
		return false
	var a: Dictionary = _actors.actor_view(helper)
	var b: Dictionary = _actors.actor_view(patient)
	if not _actors.can_sense(a["pixel"],0,b["pixel"],0,MEDICAL_ALLY_REACH):
		return false
	if target["source"] == 0:
		return _debit(base,{"bandage":1})
	return _supplies.consume_npc_bandage(helper,target["source"])

# C02c R6b foundation: physical repair transaction for an authorized worker.
# The caller owns community authorization, membership and task priorities.
# Reuse the construction authority's atomic material debit and HP update.
var _repair_membership: Callable

func bind_repair_membership(check: Callable) -> bool:
	if _repair_membership.is_valid() or not check.is_valid():
		return false
	_repair_membership = check
	return true

func _repair_member(id: int,worker: int) -> bool:
	return _repair_membership.is_valid() and _repair_membership.call(worker) == id

func _repair_worker_ready(id: int,worker: int,remote: bool) -> bool:
	return _aligned() and worker_repair_enabled(id) and _repair_member(id,worker) and _stocks.has(id) and _worker_location(id,worker,remote)

func _repair_candidate(id: int,cell: Vector3i,counts: Dictionary) -> Dictionary:
	if cell.z!=0 or _bases.base_at(cell)!=id:
		return {}
	var row: Dictionary = _site.structure_view(cell)
	if row.is_empty() or Construction.MAX_HP[row["kind"]]-row["hp"]<Construction.REPAIR_HP or counts.get(Construction.REPAIR_ITEM[row["kind"]],0)<=0:
		return {}
	return {"cell":cell,"hp":row["hp"],"maximum":Construction.MAX_HP[row["kind"]]}

func worker_repair_access(id: int,cell: Vector3i,worker: int,remote: bool = false) -> bool:
	if not _repair_worker_ready(id,worker,remote) or _repair_candidate(id,cell,_stocks[id].snapshot()["counts"]).is_empty():
		return false
	return _site._can_interact(_actors.actor_view(worker),cell)

func commit_worker_repair(id: int,cell: Vector3i,worker: int,remote: bool = false) -> bool:
	if not worker_repair_access(id,cell,worker,remote):
		return false
	var stock: RefCounted = _stocks[id]
	if not _site.maintain_structure(stock,cell):
		return false
	if stock.snapshot()["counts"].is_empty():
		_stocks.erase(id)
	return true

# Candidate discovery only; the scheduler must enforce authorization,
# affiliation and survival priorities before requesting or committing work.
func worker_repair_jobs(id: int,worker: int,reserved: Dictionary,remote: bool = false) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	if not _repair_worker_ready(id,worker,remote):
		return jobs
	var counts: Dictionary = _stocks[id].snapshot()["counts"]
	var origin: Vector2i = _actors.actor_view(worker)["pixel"]
	for cell: Vector3i in _site.snapshot():
		if reserved.has(cell):
			continue
		var candidate := _repair_candidate(id,cell,counts)
		if not candidate.is_empty():
			jobs.append(candidate)
	# Lowest relative integrity first, then distance and stable coordinates.
	jobs.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var left: int = a["hp"]*b["maximum"]
		var right: int = b["hp"]*a["maximum"]
		if left != right:
			return left < right
		var da: int = origin.distance_squared_to(Placement.center(a["cell"]))
		var db: int = origin.distance_squared_to(Placement.center(b["cell"]))
		if da != db:
			return da < db
		var ca: Vector3i = a["cell"]
		var cb: Vector3i = b["cell"]
		return ca.y < cb.y or (ca.y == cb.y and ca.x < cb.x))
	return jobs

const RepairRoute = preload("res://shelter/auto_farm_route.gd")

func worker_repair_route(id: int,worker: int,cell: Vector3i,remote: bool = false) -> Dictionary:
	# Revalidate just the selected target and stock. The discovery pass
	# already sorted candidates; no full structure scan/sort per route.
	if not _repair_worker_ready(id,worker,remote) or _repair_candidate(id,cell,_stocks[id].snapshot()["counts"]).is_empty():
		return {}
	return RepairRoute.next_step(_site,_bases.base_view(id)["bounds"],_actors.actor_view(worker)["pixel"],cell,true)

# Explicit opt-in per claimed community. Default off for legacy sessions.
var _worker_repair_bases: Dictionary = {}

func worker_repair_enabled(id: int) -> bool:
	return _bases != null and _worker_repair_bases.has(id) and _bases.base_view(id).get("claimed",false)

func toggle_worker_repair(id: int) -> bool:
	if not _aligned() or not _bases.can_access_stock(id):
		return false
	if _worker_repair_bases.has(id):
		_worker_repair_bases.erase(id)
	else:
		_worker_repair_bases[id] = true
	return true

func clear_worker_repair(id: int) -> void:
	_worker_repair_bases.erase(id)

func prune_worker_repair() -> void:
	for id in _worker_repair_bases.keys():
		if not _bases.base_view(id).get("claimed",false):
			_worker_repair_bases.erase(id)

func repair_checkpoint() -> Array:
	var ids: Array = []
	for id in _worker_repair_bases:
		if worker_repair_enabled(id):
			ids.append(id)
	ids.sort()
	return ids

func restore_repair_bases(ids: Array) -> bool:
	if _bases == null or ids.size() > Bases.MAX_BASES:
		return false
	var candidate: Dictionary = {}
	var previous: int = 0
	for id in ids:
		if typeof(id) != TYPE_INT or id <= previous or not _bases.base_view(id).get("claimed",false):
			return false
		candidate[id] = true
		previous = id
	_worker_repair_bases = candidate
	return true

## R6c: explicit stock targets, one shelf-stable unit physically carried per NPC.
## Policy and cargo are stored separately from the unchanged H05c stock schema.
const SUPPLY_ITEMS = Containers.COMMUNITY_ITEMS
const SUPPLY_TARGETS := {"water":4,"food":4,"bandage":2,"wood":4,"stone":4,"scrap":3,"cloth":2,"seed":3,"seed_carrot":3,"seed_corn":3}
var _supply_marks: Dictionary = {}
var _supply_cargo: Dictionary = {}

func supply_enabled(base: int,item: String) -> bool:
	return _bases != null and _bases.base_view(base).get("claimed",false) and _supply_marks.get(base,{}).has(item)

func supply_mark_count(base: int) -> int:
	return _supply_marks.get(base,{}).size() if _bases != null and _bases.base_view(base).get("claimed",false) else 0

func toggle_supply(base: int,item: String) -> bool:
	if not _aligned() or not _bases.can_access_stock(base) or item not in SUPPLY_ITEMS or not Crops.supports_item(item,_seed_catalog,_varieties):
		return false
	var marks: Dictionary = _supply_marks.get(base,{})
	if marks.has(item):
		marks.erase(item)
	else:
		marks[item]=true
	if marks.is_empty():
		_supply_marks.erase(base)
	else:
		_supply_marks[base]=marks
	return true

func clear_supply_base(base: int) -> void:
	_supply_marks.erase(base)

func prune_supply_bases() -> void:
	for base in _supply_marks.keys():
		if not _bases.base_view(base).get("claimed",false):
			_supply_marks.erase(base)

func supply_cargo(worker: int) -> Dictionary:
	return _supply_cargo.get(worker,{}).duplicate(true)

func _cargo_live(worker: int) -> bool:
	return _actors.actor_view(worker).get("state",-1) in [Registry.State.ROUTINE,Registry.State.FLEE]

func _incoming_supply(base: int) -> Dictionary:
	var incoming := {}
	for worker in _supply_cargo:
		var row: Dictionary = _supply_cargo[worker]
		if row["base"]==base and _cargo_live(worker):
			var item: String = row["item"]
			incoming[item]=incoming.get(item,0)+1
	return incoming

func supply_in_transit(base: int) -> int:
	var count := 0
	for value in _incoming_supply(base).values():
		count += int(value)
	return count

func _supply_need(base: int,item: String) -> bool:
	if not supply_enabled(base,item):
		return false
	var stock: RefCounted = _stocks.get(base)
	if stock == null:
		stock = _new_stock()
	var incoming := _incoming_supply(base)
	if stock.quantity(item)+incoming.get(item,0)>=SUPPLY_TARGETS[item]:
		return false
	incoming[item]=incoming.get(item,0)+1
	return not stock._candidate(incoming).is_empty()

func supply_sources(base: int,worker: int,reserved: Dictionary,remote: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _forage_actor(base,worker,remote) or not _repair_member(base,worker) or _supply_cargo.has(worker) or supply_mark_count(base)==0 or expedition_phase(base,worker)==EXP_RETURN:
		return result
	var items: Array[String] = []
	for item in SUPPLY_ITEMS:
		if _supply_need(base,item):
			items.append(item)
	if items.is_empty():
		return result
	var limit := RationRoute.bounds_pixels(_bases.base_view(base)["bounds"]).grow(_travel_margin(base,worker))
	for row in _supplies.npc_supply_sources(worker,items,remote):
		if reserved.has(row["source"]) or not limit.has_point(row["pixel"]) or _bases.base_at(RationRoute.cell(row["pixel"]))!=0:
			continue
		result.append(row)
	return result

func supply_pickup_route(base: int,worker: int,target: Dictionary,remote: bool = false) -> Dictionary:
	if target not in supply_sources(base,worker,{},remote):
		return {}
	return RationRoute.next_step(_site,_bases,base,_bases.base_view(base)["bounds"],_actors.actor_view(worker)["pixel"],target["pixel"],false,RationRoute.ACCESS,true,_travel_margin(base,worker),_travel_region(base,worker,remote))

func commit_supply_pickup(base: int,worker: int,target: Dictionary,remote: bool = false) -> bool:
	if target not in supply_sources(base,worker,{},remote) or _bases.worker_inside(base,worker):
		return false
	# Debit exactly one source unit; assignment is synchronous and infallible.
	if not _supplies.take_npc_supply(worker,target["source"],target["item"],remote):
		return false
	_supply_cargo[worker]={"worker":worker,"base":base,"source":target["source"],"item":target["item"]}
	request_expedition_return(base,worker)
	return true

func supply_deposit_target(base: int,worker: int,remote: bool = false) -> Dictionary:
	var row := supply_cargo(worker)
	if row.is_empty() or row["base"]!=base or not _forage_actor(base,worker,remote) or not _repair_member(base,worker):
		return {}
	var stock: RefCounted = _stocks.get(base)
	if stock != null and stock._candidate({row["item"]:1}).is_empty():
		return {}
	var point := ration_point(base)
	return {} if point.is_empty() else {"source":0,"pixel":point["pixel"]}

func commit_supply_deposit(base: int,worker: int,remote: bool = false) -> bool:
	var target := supply_deposit_target(base,worker,remote)
	if target.is_empty() or not _bases.worker_inside(base,worker) or not _actors.can_sense(_actors.actor_view(worker)["pixel"],0,target["pixel"],0,RationRoute.ACCESS):
		return false
	var item: String = _supply_cargo[worker]["item"]
	var stock: RefCounted = _stocks.get(base)
	if stock == null:
		stock = _new_stock()
	# A full destination leaves the physical cargo with the carrier.
	if not stock.apply({item:1}):
		return false
	_stocks[base]=stock
	_supply_cargo.erase(worker)
	return true

func supply_checkpoint() -> Dictionary:
	var marks: Array = []
	var bases: Array = _supply_marks.keys()
	bases.sort()
	for base in bases:
		for item in SUPPLY_ITEMS:
			if supply_enabled(base,item):
				marks.append({"base":base,"item":item})
	var cargo: Array = []
	var ids: Array = _supply_cargo.keys()
	ids.sort()
	for worker in ids:
		cargo.append(supply_cargo(worker))
	return {"marks":marks,"cargo":cargo}

func restore_supply(marks: Array,cargo: Array) -> bool:
	if _bases==null or marks.size()>Bases.MAX_BASES*SUPPLY_ITEMS.size() or cargo.size()>Registry.MAX_ENTITIES-1:
		return false
	var staged_marks := {}
	var last_base := 0
	var last_item := -1
	for row in marks:
		if typeof(row)!=TYPE_DICTIONARY or row.size()!=2 or typeof(row.get("base"))!=TYPE_INT or typeof(row.get("item"))!=TYPE_STRING:
			return false
		var base: int = row["base"]
		var item: String = row["item"]
		var index: int = SUPPLY_ITEMS.find(item)
		if index<0 or not Crops.supports_item(item,_seed_catalog,_varieties) or not _bases.base_view(base).get("claimed",false) or base<last_base or (base==last_base and index<=last_item):
			return false
		var entries: Dictionary = staged_marks.get(base,{})
		entries[item]=true
		staged_marks[base]=entries
		last_base=base
		last_item=index
	var staged_cargo := {}
	var prior: int = _actors.player_id()
	for row in cargo:
		if typeof(row)!=TYPE_DICTIONARY or row.size()!=4 or typeof(row.get("worker"))!=TYPE_INT or typeof(row.get("base"))!=TYPE_INT or typeof(row.get("source"))!=TYPE_INT or typeof(row.get("item"))!=TYPE_STRING:
			return false
		var worker: int = row["worker"]
		if worker<=prior or _actors.actor_view(worker).is_empty() or _bases.base_view(row["base"]).is_empty() or not _supplies.npc_supply_source_exists(row["source"]) or row["item"] not in SUPPLY_ITEMS or not Crops.supports_item(row["item"],_seed_catalog,_varieties):
			return false
		# A dead, transformed or reassigned carrier keeps its inaccessible
		# cargo; no remote return, duplication or credit after abandonment.
		staged_cargo[worker]=row.duplicate()
		prior=worker
	_supply_marks=staged_marks
	_supply_cargo=staged_cargo
	return true

## R7a: the first resident initializes a default autonomy preset. Explicit
## player changes remain authoritative; joining again never resets a pause.
const SCOUT_OUT_TICKS := 360
const SCOUT_CYCLE_TICKS := 600
const SCOUT_REACH := 16
const SCOUT_OFFSET := 48
var _autonomy_initialized: Dictionary = {}
var _scout_bases: Dictionary = {}
var _scout_memory = ScoutMemory.new()

func autonomy_initialized(base: int) -> bool:
	return _autonomy_initialized.has(base)

func scout_enabled(base: int) -> bool:
	return _bases!=null and _bases.base_view(base).get("claimed",false) and _scout_bases.has(base)

func autonomy_status(base: int) -> String:
	if not _bases.base_view(base).get("claimed",false):
		return "OFF"
	var count:=supply_mark_count(base)
	var repair:=worker_repair_enabled(base)
	var scout:=scout_enabled(base)
	if count==SUPPLY_ITEMS.size() and repair and scout:
		return "AUTO"
	return "PARCIAL" if count>0 or repair or scout else "OFF"

func _set_autonomy(base: int,enabled: bool) -> void:
	_autonomy_initialized[base]=true
	if enabled:
		_worker_repair_bases[base]=true
		_scout_bases[base]=true
		var marks: Dictionary={}
		for item in SUPPLY_ITEMS:
			if Crops.supports_item(item,_seed_catalog,_varieties):
				marks[item]=true
		_supply_marks[base]=marks
	else:
		_worker_repair_bases.erase(base)
		_scout_bases.erase(base)
		_supply_marks.erase(base)
		request_expedition_return(base)

func initialize_autonomy(base: int) -> bool:
	if not _aligned() or not _bases.can_access_stock(base):
		return false
	if not _autonomy_initialized.has(base):
		_set_autonomy(base,true)
	return true

func toggle_autonomy(base: int) -> bool:
	if not _aligned() or not _bases.can_access_stock(base):
		return false
	_set_autonomy(base,autonomy_status(base)!="AUTO")
	return true

func clear_scout_base(base: int) -> void:
	_scout_bases.erase(base)
	_finish_expedition(base)
	# Preserve initialized state: reclaiming or adding a resident must not
	# silently re-enable a policy that the player has just revoked.

func prune_scout_bases() -> void:
	for id in _scout_bases.keys():
		if not _bases.base_view(id).get("claimed",false):
			_scout_bases.erase(id)

func autonomy_checkpoint() -> Dictionary:
	var ids: Array=_autonomy_initialized.keys()
	ids.sort()
	var scouts: Array=[]
	for id in ids:
		if scout_enabled(id):
			scouts.append(id)
	return {"initialized":ids,"scout_bases":scouts}

func restore_autonomy(initialized: Array,scouts: Array) -> bool:
	if _bases==null or initialized.size()>Bases.MAX_BASES or scouts.size()>initialized.size():
		return false
	var staged: Dictionary={}
	var previous:=0
	for id in initialized:
		if typeof(id)!=TYPE_INT or id<=previous or _bases.base_view(id).is_empty():
			return false
		staged[id]=true
		previous=id
	var staged_scouts: Dictionary={}
	previous=0
	for id in scouts:
		if typeof(id)!=TYPE_INT or id<=previous or not staged.has(id) or not _bases.base_view(id).get("claimed",false):
			return false
		staged_scouts[id]=true
		previous=id
	_autonomy_initialized=staged
	_scout_bases=staged_scouts
	return true

# R7b: individual memory is fed only by position, line of sight and actual
# sensed danger. Pausing communal work does not delete learned information.
func _scout_now() -> int:
	return _clock.day_index()*Clock.TICKS_PER_DAY+_clock.tick_of_day()

func scout_observe(base: int,worker: int) -> void:
	if not scout_enabled(base) or not _forage_actor(base,worker) or not _repair_member(base,worker):
		return
	var now:=_scout_now()
	var first: bool=not _scout_memory.has_visits(worker)
	_scout_memory.visit(worker,_actors.actor_view(worker)["pixel"],now)
	if first or now%30==0:
		for row in _supplies.npc_scout_sources(worker):
			_scout_memory.source(worker,row["pixel"],row["source"],row["mask"],now)

func scout_observe_danger(base: int,worker: int,enemy: int) -> void:
	if not scout_enabled(base) or not _repair_member(base,worker) or worker not in _actors.active_ids() or enemy not in _actors.active_ids():
		return
	var actor: Dictionary=_actors.actor_view(worker)
	var threat: Dictionary=_actors.actor_view(enemy)
	if actor.get("floor")!=0 or threat.get("state")!=Registry.State.TRANSFORMED or not _actors.can_sense(actor["pixel"],0,threat["pixel"],threat["floor"],80):
		return
	_scout_memory.danger(worker,threat["pixel"],_scout_now())
	request_expedition_return(base,worker)

func scout_memory_checkpoint() -> Array:
	return _scout_memory.checkpoint()

func restore_scout_memory(rows: Array) -> bool:
	return _scout_memory.restore(rows,_actors,_supplies,_bases,_scout_now())

func scout_memory_summary(worker: int) -> Dictionary:
	return _scout_memory.summary(worker,_scout_now())

# Contact is local, bilateral and verified against current geometry. Knowing a
# source never authorizes stock debit; supply collection retains physical gates.
const REPORT_REACH := 48
const REPORT_INTERVAL := 60
const REPORT_CONTACT_ATTEMPTS := 3

func scout_report_eligible(base: int,worker: int) -> bool:
	return scout_enabled(base) and _forage_actor(base,worker) and _repair_member(base,worker) and _bases.worker_inside(base,worker)

func scout_exchange(base: int,first: int,second: int) -> int:
	if first==second or not scout_report_eligible(base,first) or not scout_report_eligible(base,second):
		return 0
	var a: Dictionary=_actors.actor_view(first)
	var b: Dictionary=_actors.actor_view(second)
	if not _actors.can_sense(a["pixel"],0,b["pixel"],0,REPORT_REACH):
		return 0
	var now:=_scout_now()
	return _scout_memory.transmit(first,second,now)+_scout_memory.transmit(second,first,now)

func scout_report_checkpoint() -> Array:
	return _scout_memory.report_checkpoint()

func restore_scout_reports(rows: Array) -> bool:
	return _scout_memory.restore_reports(rows,_actors,_supplies,_scout_now())

func scout_report_summary(worker: int) -> Dictionary:
	return _scout_memory.report_summary(worker,_scout_now())

func scout_known_sources(worker: int) -> Array[Dictionary]:
	return _scout_memory.remembered(worker,_scout_now())

func scout_known_risk(worker: int,pixel: Vector2i) -> bool:
	return _scout_memory.risky(worker,pixel,_scout_now())

# Remembered containers are navigational hints only. Their latest stock is
# unknown until sensed again; regular supply_sources/commit must authorize
# any debit. No route may enter another claim or a recently sensed hazard.
func _scout_safe_route(base: int,worker: int,territory: Rect2i,origin: Vector2i,target: Vector2i) -> Dictionary:
	var now:=_scout_now()
	if _scout_memory.risky(worker,target,now) or _bases.base_at(RationRoute.cell(target))!=0:
		return {}
	var route:=RationRoute.next_step(_site,_bases,base,territory,origin,target,false,SCOUT_REACH,true)
	if route.get("status")=="walking" and not _scout_memory.risky(worker,origin,now) and _scout_memory.risky(worker,origin+route["delta"],now):
		return {}
	return route

func scout_route(base: int,worker: int) -> Dictionary:
	if not scout_enabled(base) or not _forage_actor(base,worker) or not _repair_member(base,worker) or _supply_cargo.has(worker):
		return {}
	var territory: Rect2i=_bases.base_view(base)["bounds"]
	var claim:=RationRoute.bounds_pixels(territory)
	var now:=_scout_now()
	var absolute:=now+worker*137
	var cycle:=floori(float(absolute)/SCOUT_CYCLE_TICKS)
	var phase:=posmod(absolute,SCOUT_CYCLE_TICKS)
	var origin: Vector2i=_actors.actor_view(worker)["pixel"]
	if phase>=SCOUT_OUT_TICKS:
		var home:=ration_point(base)
		if home.is_empty():
			return {}
		var route:=RationRoute.next_step(_site,_bases,base,territory,origin,home["pixel"],true)
		if route.get("status")=="walking":
			route["mode"]="return"
			return route
		return {}
	# Keep a chosen destination for the whole outward phase, even as newly
	# visited cells enter memory. Replan only on route failure or danger.
	var plan: Dictionary=_scout_memory.planned(worker)
	if plan.get("value")==base and floori(float(plan["tick"]+worker*137)/SCOUT_CYCLE_TICKS)==cycle and claim.grow(RationRoute.FORAGE_MARGIN).has_point(plan["pixel"]):
		var route:=_scout_safe_route(base,worker,territory,origin,plan["pixel"])
		if not route.is_empty():
			route["mode"]="scout"
			return route
	var center:=claim.get_center()
	var candidates: Array[Dictionary]=[]
	for row in _scout_memory.remembered(worker,now):
		var target: Vector2i=row["pixel"]
		if not claim.grow(RationRoute.FORAGE_MARGIN).has_point(target) or _actors.can_sense(origin,0,target,0,Containers.NPC_DISCOVERY_RANGE):
			continue
		var needed:=false
		for index in range(SUPPLY_ITEMS.size()):
			if (row["mask"]&(1<<index))!=0 and _supply_need(base,SUPPLY_ITEMS[index]):
				needed=true
		if needed:
			candidates.append({"pixel":target,"rank":-2,"tie":row["value"]})
	for offset in [48,112]:
		var points: Array[Vector2i]=[
			Vector2i(claim.end.x+offset,center.y),Vector2i(center.x,claim.end.y+offset),
			Vector2i(claim.position.x-offset,center.y),Vector2i(center.x,claim.position.y-offset)]
		for i in range(points.size()):
			var target:=points[posmod(cycle+worker+i,points.size())]
			candidates.append({"pixel":target,"rank":_scout_memory.last_visit(worker,target),"tie":offset*4+i})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		return a["rank"]<b["rank"] or (a["rank"]==b["rank"] and a["tie"]<b["tie"]))
	var attempts:=0
	for entry in candidates:
		var target: Vector2i=entry["pixel"]
		if not Movement.walkable(target,0) or _site.blocked_at(target,0) or _scout_memory.risky(worker,target,now) or _bases.base_at(RationRoute.cell(target))!=0:
			continue
		if attempts>=3:
			break
		attempts+=1
		var route:=_scout_safe_route(base,worker,territory,origin,target)
		if not route.is_empty():
			_scout_memory.goal(worker,target,base,now)
			route["mode"]="scout"
			return route
	return {}

## R7c: one autonomous expedition per base, at most four in the active world.
## Longer scope is granted only to the assigned resident while the mission
## exists. Returning expands the emergency navigation margin, not new looting.
const EXP_IDLE := 0
const EXP_OUT := 1
const EXP_RETURN := 2
const EXP_OUT_TICKS := 900
const EXP_COOLDOWN := 1200
const EXP_MAX_ACTIVE := 4
var _expeditions: Dictionary={}

func expedition_phase(base: int,worker: int) -> int:
	var row: Dictionary=_expeditions.get(base,{})
	return row.get("phase",EXP_IDLE) if row.get("worker")==worker else EXP_IDLE

func expedition_view(base: int) -> Dictionary:
	return _expeditions.get(base,{}).duplicate()

func _travel_margin(base: int,worker: int) -> int:
	match expedition_phase(base,worker):
		EXP_OUT: return RationRoute.EXPEDITION_MARGIN
		EXP_RETURN: return RationRoute.RETURN_MARGIN
	return RationRoute.FORAGE_MARGIN

func _active_region() -> Rect2i:
	var center: Vector2i=_actors.actor_view(_actors.player_id())["chunk"]
	var low:=Vector2i(maxi(center.x-Terrain.ACTIVE_RADIUS,Terrain.MIN_CHUNK),maxi(center.y-Terrain.ACTIVE_RADIUS,Terrain.MIN_CHUNK))
	var high:=Vector2i(mini(center.x+Terrain.ACTIVE_RADIUS,Terrain.MAX_CHUNK),mini(center.y+Terrain.ACTIVE_RADIUS,Terrain.MAX_CHUNK))+Vector2i.ONE
	return Rect2i(low*Terrain.CHUNK_SIZE,(high-low)*Terrain.CHUNK_SIZE)

func _travel_region(base: int,worker: int,remote: bool = false) -> Rect2i:
	if remote:
		var chunk: Vector2i = _actors.actor_view(worker)["chunk"]
		return Rect2i(chunk*Terrain.CHUNK_SIZE,Vector2i.ONE*Terrain.CHUNK_SIZE)
	return _active_region() if expedition_phase(base,worker)!=EXP_IDLE else Rect2i()

func _finish_expedition(base: int) -> void:
	if not _expeditions.has(base) or _expeditions[base]["phase"]==EXP_IDLE:
		return
	_expeditions[base]={"base":base,"worker":0,"phase":EXP_IDLE,"target":Vector2i.ZERO,"tick":_scout_now()}

func request_expedition_return(base: int,worker: int=0) -> void:
	var row: Dictionary=_expeditions.get(base,{})
	if row.get("phase")==EXP_OUT and (worker==0 or row["worker"]==worker):
		row["phase"]=EXP_RETURN

func prune_expeditions(member: Callable) -> void:
	for base in _expeditions.keys():
		var row: Dictionary=_expeditions[base]
		if row["phase"]==EXP_IDLE:
			continue
		var actor: Dictionary=_actors.actor_view(row["worker"])
		if not _bases.base_view(base).get("claimed",false) or actor.get("state",-1) not in [Registry.State.ROUTINE,Registry.State.FLEE] or member.call(row["worker"])!=base:
			_finish_expedition(base)
			continue
		if not scout_enabled(base) or _scout_now()-row["tick"]>=EXP_OUT_TICKS:
			request_expedition_return(base,row["worker"])

func _expedition_ready(base: int,worker: int) -> bool:
	if not scout_enabled(base) or not _forage_actor(base,worker) or not _repair_member(base,worker) or not _bases.worker_inside(base,worker) or _supply_cargo.has(worker):
		return false
	var row: Dictionary=_expeditions.get(base,{})
	if not row.is_empty() and (row["phase"]!=EXP_IDLE or _scout_now()-row["tick"]<EXP_COOLDOWN):
		return false
	var count:=0
	for mission in _expeditions.values():
		if mission["phase"]!=EXP_IDLE:
			count+=1
	if count>=EXP_MAX_ACTIVE:
		return false
	# Start after at least three local waypoint neighborhoods were actually
	# traversed; no magic map knowledge at recruitment.
	var claim:=RationRoute.bounds_pixels(_bases.base_view(base)["bounds"])
	var center:=claim.get_center()
	var visited:=0
	for offset in [48,112]:
		for target in [Vector2i(claim.end.x+offset,center.y),Vector2i(center.x,claim.end.y+offset),Vector2i(claim.position.x-offset,center.y),Vector2i(center.x,claim.position.y-offset)]:
			if _scout_memory.last_visit(worker,target)>=0:
				visited+=1
	return visited>=3

func start_expedition(base: int,worker: int) -> bool:
	if not _expedition_ready(base,worker):
		return false
	var territory: Rect2i=_bases.base_view(base)["bounds"]
	var claim:=RationRoute.bounds_pixels(territory)
	var region:=_active_region()
	var origin: Vector2i=_actors.actor_view(worker)["pixel"]
	var now:=_scout_now()
	var center:=claim.get_center()
	var candidates: Array[Dictionary]=[]
	for row in _scout_memory.remembered(worker,now):
		var target: Vector2i=row["pixel"]
		if claim.grow(RationRoute.FORAGE_MARGIN).has_point(target) or not claim.grow(RationRoute.EXPEDITION_MARGIN).has_point(target):
			continue
		for i in range(SUPPLY_ITEMS.size()):
			if (row["mask"]&(1<<i))!=0 and _supply_need(base,SUPPLY_ITEMS[i]):
				candidates.append({"pixel":target,"rank":-2,"tie":row["value"]})
				break
	var cycle:=floori(float(now+worker*137)/SCOUT_CYCLE_TICKS)
	for offset in [224,320]:
		var points: Array[Vector2i]=[Vector2i(claim.end.x+offset,center.y),Vector2i(center.x,claim.end.y+offset),Vector2i(claim.position.x-offset,center.y),Vector2i(center.x,claim.position.y-offset)]
		for i in range(points.size()):
			var target:=points[posmod(cycle+worker+i,points.size())]
			candidates.append({"pixel":target,"rank":_scout_memory.last_visit(worker,target),"tie":offset*4+i})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		return a["rank"]<b["rank"] or (a["rank"]==b["rank"] and a["tie"]<b["tie"]))
	var attempts:=0
	for entry in candidates:
		var target: Vector2i=entry["pixel"]
		if not region.has_point(target) or not Movement.walkable(target,0) or _site.blocked_at(target,0) or _bases.base_at(RationRoute.cell(target))!=0 or _scout_memory.risky(worker,target,now):
			continue
		if attempts>=3:
			break
		attempts+=1
		var route:=RationRoute.next_step(_site,_bases,base,territory,origin,target,false,SCOUT_REACH,true,RationRoute.EXPEDITION_MARGIN,region)
		if route.get("status")!="walking" or _scout_memory.risky(worker,origin+route["delta"],now):
			continue
		_expeditions[base]={"base":base,"worker":worker,"phase":EXP_OUT,"target":target,"tick":now}
		return true
	return false

func expedition_route(base: int,worker: int) -> Dictionary:
	var phase:=expedition_phase(base,worker)
	if phase==EXP_IDLE or not _repair_member(base,worker) or not _forage_actor(base,worker):
		return {}
	var now:=_scout_now()
	var row: Dictionary=_expeditions[base]
	var origin: Vector2i=_actors.actor_view(worker)["pixel"]
	var territory: Rect2i=_bases.base_view(base)["bounds"]
	if phase==EXP_OUT:
		if not scout_enabled(base) or now-row["tick"]>=EXP_OUT_TICKS or _supply_cargo.has(worker) or _scout_memory.risky(worker,row["target"],now):
			request_expedition_return(base,worker)
		else:
			var route:=RationRoute.next_step(_site,_bases,base,territory,origin,row["target"],false,SCOUT_REACH,true,RationRoute.EXPEDITION_MARGIN,_active_region())
			if route.get("status")=="walking" and not _scout_memory.risky(worker,origin+route["delta"],now):
				route["mode"]="expedition"
				return route
			# At destination, or obstructed: return without inventing success.
			request_expedition_return(base,worker)
	var home:=ration_point(base)
	if home.is_empty():
		return {}
	var route:=RationRoute.next_step(_site,_bases,base,territory,origin,home["pixel"],true,RationRoute.ACCESS,false,RationRoute.RETURN_MARGIN,_active_region())
	if route.get("status")=="access":
		_finish_expedition(base)
		return {"status":"home","mode":"expedition_return"}
	if route.get("status")=="walking":
		route["mode"]="expedition_return"
		return route
	return {}

func expedition_checkpoint() -> Array:
	var rows: Array=[]
	var keys:=_expeditions.keys()
	keys.sort()
	for base in keys:
		rows.append(expedition_view(base))
	return rows

func restore_expeditions(rows: Array,membership: Callable) -> bool:
	if rows.size()>Bases.MAX_BASES:
		return false
	var staged: Dictionary={}
	var workers: Dictionary={}
	var last:=0
	var active:=0
	for row in rows:
		if typeof(row)!=TYPE_DICTIONARY or row.size()!=5 or typeof(row.get("base"))!=TYPE_INT or typeof(row.get("worker"))!=TYPE_INT or typeof(row.get("phase"))!=TYPE_INT or typeof(row.get("target"))!=TYPE_VECTOR2I or typeof(row.get("tick"))!=TYPE_INT:
			return false
		var base: int=row["base"]
		var worker: int=row["worker"]
		var phase: int=row["phase"]
		var claim: Dictionary=_bases.base_view(base)
		if base<=last or claim.is_empty() or not autonomy_initialized(base) or row["tick"]<0 or row["tick"]>_scout_now() or phase not in [EXP_IDLE,EXP_OUT,EXP_RETURN]:
			return false
		if phase==EXP_IDLE:
			if worker!=0 or row["target"]!=Vector2i.ZERO:
				return false
		else:
			var actor: Dictionary=_actors.actor_view(worker)
			var target: Vector2i=row["target"]
			var bounds:=RationRoute.bounds_pixels(claim["bounds"])
			if worker<=1 or workers.has(worker) or not claim.get("claimed",false) or actor.is_empty() or membership.call(worker)!=base or not Movement.in_world(target) or not bounds.grow(RationRoute.EXPEDITION_MARGIN).has_point(target):
				return false
			# A save immediately following death or infection is legitimate;
			# pruning in the next AI interval ends that mission without credit.
			if phase==EXP_OUT and (not scout_enabled(base) or _supply_cargo.has(worker)):
				return false
			workers[worker]=true
			active+=1
			if active>EXP_MAX_ACTIVE:
				return false
		staged[base]=row.duplicate()
		last=base
	_expeditions=staged
	return true
