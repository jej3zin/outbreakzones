extends RefCounted
## S07a: single-threaded domain adapter, not a scene or disk-save implementation.
const Agriculture = preload("res://shelter/base_agriculture.gd")
const Power = preload("res://shelter/base_power.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Foods = preload("res://survival/food_catalog.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Needs = preload("res://survival/needs.gd")
const Injuries = preload("res://survival/injuries.gd")
const Exposure = preload("res://survival/exposure.gd")
const Climate = preload("res://world/climate.gd")
enum Activity { REST, WALK, SPRINT, SLEEP }
var _maintenance: RefCounted
var _power: RefCounted
var _agriculture: RefCounted
var _seed_catalog: bool = false
var _varieties: bool = false
var _water_profile: bool = false
var _treatment_profile: bool = false
var _clock: RefCounted
var _actors: RefCounted
var _supplies: RefCounted
var _needs: RefCounted
var _injuries: RefCounted
var _exposure: RefCounted
# Derived cache only; excluded from checkpoints and never a time authority.
var _climate_slot: int = -1
var _climate_seed: int = 0
var _climate_ambient: int = 0
var _climate_rain: bool = false

func configure(clock: RefCounted, actors: RefCounted, supplies: RefCounted, seed_catalog: bool = false, varieties: bool = false, water_profile: bool = false, treatment_profile: bool = false) -> bool:
	if (treatment_profile and not water_profile) or (water_profile and (not varieties or not supplies is Containers or not supplies.uses_thermal_profile())) or (varieties and not seed_catalog) or _clock != null or not clock is Clock or not actors is Registry or not supplies is Containers or not supplies.owns_registry(actors) or (supplies.uses_food_profile() and not varieties):
		return false
	var needs = Needs.new()
	var injuries = Injuries.new()
	var exposure = Exposure.new()
	if not needs.configure(clock,actors) or not injuries.configure(clock,actors,supplies) or not exposure.configure(clock,actors):
		return false
	_clock = clock
	_actors = actors
	_supplies = supplies
	_seed_catalog = seed_catalog
	_varieties = varieties
	_water_profile = water_profile
	_treatment_profile = treatment_profile
	_needs = needs
	_injuries = injuries
	_exposure = exposure
	return true

func _now() -> int:
	return _clock.day_index() * Clock.TICKS_PER_DAY + _clock.tick_of_day()

func _aligned() -> bool:
	if _clock == null:
		return false
	var actor: Dictionary = _actors.actor_view(_actors.player_id())
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	var tick: int = _now()
	return _needs.synchronized_at(tick) and _injuries.synchronized_at(tick,actor["health"]) and _exposure.synchronized_at(tick)

func can_sprint() -> bool:
	return _aligned() and _needs.can_sprint() and _injuries.can_sprint() and _exposure.can_sprint()

func can_sleep(sheltered: bool, threatened: bool) -> bool:
	return _aligned() and sheltered and not threatened and _needs.can_sleep(_injuries)

func step(activity: Variant, ambient: Variant, sheltered: Variant, wet: Variant, threatened: Variant) -> bool:
	# This adapter owns the single clock advance. Do not call an external
	# scheduler advance as well; actor AI/combat integration is future work.
	if not _aligned() or _clock.is_paused() or typeof(activity) != TYPE_INT or activity < Activity.REST or activity > Activity.SLEEP:
		return false
	if typeof(ambient) != TYPE_INT or ambient < Exposure.AMBIENT_MIN or ambient > Exposure.AMBIENT_MAX:
		return false
	if typeof(sheltered) != TYPE_BOOL or typeof(wet) != TYPE_BOOL or typeof(threatened) != TYPE_BOOL:
		return false
	if activity == Activity.SPRINT and not can_sprint():
		return false
	if activity == Activity.SLEEP and not can_sleep(sheltered,threatened):
		return false
	if not _clock.advance_ticks(1):
		return false
	if _supplies.uses_thermal_profile():
		if _clock.tick_of_day()%Power.SLOT_TICKS == 0:
			_supplies._settle_food_slot()
	elif _supplies.uses_food_profile() and _clock.tick_of_day() == 0:
		_supplies._settle_food_day()
	# Needs and exposure first while actor is alive; sleeping requires injuries
	# at the new tick and is only eligible with no active bleeding.
	if activity == Activity.SLEEP:
		return _injuries.sync(true) and _needs.sync_sleep(_injuries) and _exposure.sync(ambient,sheltered,wet,threatened)
	return _needs.sync(activity) and _exposure.sync(ambient,sheltered,wet,threatened) and _injuries.sync(activity == Activity.REST)

func step_world(activity: Variant, seed: int, sheltered: bool, wet: bool, threatened: bool) -> bool:
	if _clock == null:
		return false
	var day: int = _clock.day_index()
	var second: int = _clock.second_of_day()
	var slot: int = Climate.slot_at(day,second)
	if slot != _climate_slot or seed != _climate_seed:
		var climate: Dictionary = Climate.sample(day,second,seed)
		_climate_ambient = int(climate["temperature_c"])*10
		_climate_rain = climate["weather"] == Climate.Weather.RAIN
		_climate_slot = slot
		_climate_seed = seed
	return step(activity,_climate_ambient,sheltered,wet or (not sheltered and _climate_rain),threatened)

func observe_hit() -> bool:
	return _clock != null and _injuries.observe_hit()

func take(container_id: int, item_id: String, amount: Variant) -> bool:
	return Crops.supports_item(item_id,_seed_catalog,_varieties) and _aligned() and not _clock.is_paused() and _supplies.take(_actors.player_id(),container_id,item_id,amount)

func deposit(container_id: int, item_id: String, amount: Variant) -> bool:
	return Crops.supports_item(item_id,_seed_catalog,_varieties) and _aligned() and not _clock.is_paused() and _supplies.deposit(_actors.player_id(),container_id,item_id,amount)

func consume(item_id: String) -> bool:
	return _aligned() and _needs.consume(_actors.player_id(),_supplies,item_id)

func bandage() -> bool:
	return _aligned() and _injuries.bandage(_actors.player_id())

func snapshot() -> Dictionary:
	# Live, fully synchronized checkpoints only; terminal states cannot overwrite
	# a live checkpoint. Existing Outbreak schema 3 remains untouched.
	if not _aligned() or _clock.is_paused():
		return {}
	return {"schema":1,"clock":_clock.snapshot(),"registry":_actors.snapshot(),"owner":_actors.player_id(),
		"supplies":_supplies.snapshot(),"needs":_needs.snapshot(),"injuries":_injuries.snapshot(),"exposure":_exposure.snapshot()}

func restore(data: Dictionary) -> bool:
	# Caller must stage the matching world clock and registry first, and provide
	# a trusted container topology. Replace only this adapter's child domains
	# after all have validated. Never independently rewind or change the world.
	if _maintenance != null or _clock == null or _clock.is_paused() or data.size() != 8 or typeof(data.get("schema")) != TYPE_INT or data["schema"] != 1:
		return false
	if typeof(data.get("owner")) != TYPE_INT or data["owner"] != _actors.player_id():
		return false
	for key in ["clock","registry","supplies","needs","injuries","exposure"]:
		if typeof(data.get(key)) != TYPE_DICTIONARY:
			return false
	if data["clock"] != _clock.snapshot() or data["registry"] != _actors.snapshot():
		return false
	var supplies: RefCounted = _supplies.empty_candidate()
	var needs = Needs.new()
	var injuries = Injuries.new()
	var exposure = Exposure.new()
	if supplies == null or not supplies.restore(data["supplies"]):
		return false
	var inventories: Array = [supplies.snapshot()["pack"]]
	for row in supplies.snapshot()["containers"]:
		inventories.append(row["inventory"])
	for inventory in inventories:
		for item in inventory["counts"]:
			if not Crops.supports_item(item,_seed_catalog,_varieties):
				return false
	if not needs.configure(_clock,_actors) or not needs.restore(data["needs"]):
		return false
	if not injuries.configure(_clock,_actors,supplies) or not injuries.restore(data["injuries"]):
		return false
	if not exposure.configure(_clock,_actors) or not exposure.restore(data["exposure"]):
		return false
	_supplies = supplies
	_needs = needs
	_injuries = injuries
	_exposure = exposure
	_climate_slot = -1
	return true

func owns_session(clock: RefCounted, actors: RefCounted) -> bool:
	return _clock == clock and _actors == actors

func status_view() -> Dictionary:
	if _clock == null:
		return {}
	return {"needs":_needs.snapshot(),"injuries":_injuries.snapshot(),"exposure":_exposure.snapshot(),"pack":_supplies.pack_view(_actors.player_id())}

func visual_sources(floor: int) -> Array[Dictionary]:
	if _supplies == null:
		return []
	return _supplies.visual_sources(floor)

# H02a internal command; not exposed by existing Survival scene or save codec.
func build_shelter(site: RefCounted, cell: Variant, kind: String) -> bool:
	if not _aligned() or _clock.is_paused():
		return false
	if _maintenance != null and not _maintenance.player_may_modify(cell):
		return false
	if site == null or site.get_script() != preload("res://shelter/placement.gd") or not site.owns_registry(_actors):
		return false
	if _agriculture != null and (not _agriculture.owns_site(site) or _agriculture.has_plot(cell)):
		return false
	return site.build(_supplies, cell, kind)

func repair_shelter(site: RefCounted, cell: Variant) -> bool:
	if not _aligned() or _clock.is_paused():
		return false
	if _maintenance != null and not _maintenance.player_may_modify(cell):
		return false
	if site == null or site.get_script() != preload("res://shelter/placement.gd") or not site.owns_registry(_actors):
		return false
	return site.repair(_supplies,cell)

func set_shelter_gate(site: RefCounted, cell: Variant, opened: Variant) -> bool:
	if not _aligned() or _clock.is_paused():
		return false
	if _maintenance != null and not _maintenance.player_may_modify(cell):
		return false
	if site == null or site.get_script() != preload("res://shelter/placement.gd") or not site.owns_registry(_actors):
		return false
	return site.set_gate(cell,opened)

# Configure once after any legacy restore, against this exact pack/topology.
func create_maintenance(bases: RefCounted, site: RefCounted) -> RefCounted:
	if _maintenance != null or not _aligned() or _clock.is_paused():
		return null
	var candidate = Maintenance.new()
	if not candidate.configure(_clock,_actors,bases,site,_supplies,_seed_catalog,_varieties):
		return null
	_maintenance = candidate
	return _maintenance

func owns_maintenance(upkeep: RefCounted) -> bool:
	return _maintenance != null and _maintenance == upkeep

func transfer_base_stock(id: int, item: String, amount: Variant, deposit_to_base: Variant) -> bool:
	return _maintenance != null and _aligned() and not _clock.is_paused() and _maintenance.transfer(id,item,amount,deposit_to_base)

func reinforce_shelter(site: RefCounted, bases: RefCounted, cell: Variant) -> bool:
	if _maintenance == null or not _aligned() or _clock.is_paused() or typeof(cell) != TYPE_VECTOR3I:
		return false
	if not _maintenance.owns_runtime(_clock,_actors,site) or not _maintenance.owns_territory(bases):
		return false
	var id: int = bases.base_at(cell)
	if id == 0 or not bases.can_access_stock(id):
		return false
	return site.reinforce(_supplies,cell)

# One energy authority, using this session's existing base stock.
func create_power(bases: RefCounted) -> RefCounted:
	if _power != null or _maintenance == null or not _aligned() or _clock.is_paused():
		return null
	var candidate = Power.new()
	if not candidate.configure(_clock,bases,_maintenance):
		return null
	_power = candidate
	return _power

func owns_power(grid: RefCounted) -> bool:
	return _power != null and _power == grid

func install_base_power(id: int, device: Variant) -> bool:
	return _power != null and _aligned() and not _clock.is_paused() and _power.install(id,device)

func set_base_lamp(id: int, requested: Variant) -> bool:
	return _power != null and _aligned() and not _clock.is_paused() and _power.set_lamp(id,requested)

# Only one farm authority may use the existing territorial stock.
func create_agriculture(bases: RefCounted, site: RefCounted) -> RefCounted:
	if _agriculture != null or _maintenance == null or not _aligned() or _clock.is_paused():
		return null
	var candidate = Agriculture.new()
	if not candidate.configure(_clock,_actors,bases,site,_maintenance,_water_profile,_treatment_profile) or not site.attach_crop_guard(candidate):
		return null
	_agriculture = candidate
	return _agriculture

func owns_agriculture(farm: RefCounted) -> bool:
	return _agriculture != null and _agriculture == farm

func plant_crop(id: int, cell: Variant, seed_id: Variant = "seed") -> bool:
	return _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.plant(id,cell,seed_id)

func water_crop(id: int, cell: Variant) -> bool:
	return _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.water(id,cell)

func harvest_crop(id: int, cell: Variant) -> bool:
	return _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.harvest(id,cell)

func uses_seed_catalog() -> bool:
	return _seed_catalog

func uses_crop_varieties() -> bool:
	return _varieties

func uses_food_profile() -> bool:
	return _supplies != null and _supplies.uses_food_profile()

func eat_next_food() -> bool:
	if not _aligned() or _clock.is_paused():
		return false
	var pack: Dictionary = _supplies.pack_view(_actors.player_id())
	var id: String = Foods.earliest(pack.get("freshness",{}))
	return consume("food" if id.is_empty() else id)

func preserve_food(id: int,item: String) -> bool:
	return uses_food_profile() and _maintenance != null and _aligned() and not _clock.is_paused() and _maintenance.preserve_food(id,item)

func uses_thermal_profile() -> bool:
	return _supplies != null and _supplies.uses_thermal_profile()

func set_base_fridge(id: int,requested: Variant) -> bool:
	return _power != null and _aligned() and not _clock.is_paused() and _power.set_fridge(id,requested)

func uses_water_profile() -> bool:
	return _water_profile

func install_rain_collector(id: int) -> bool:
	return _water_profile and _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.install_collector(id)

func set_auto_irrigation(id: int,requested: Variant) -> bool:
	return _water_profile and _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.set_irrigation(id,requested)

func uses_treatment_profile() -> bool:
	return _treatment_profile

func install_water_treatment(id: int) -> bool:
	return _treatment_profile and _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.install_treatment(id)

func operate_water_treatment(id: int) -> bool:
	return _treatment_profile and _agriculture != null and _aligned() and not _clock.is_paused() and _agriculture.operate_treatment(id)
