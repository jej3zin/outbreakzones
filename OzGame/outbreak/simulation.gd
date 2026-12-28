extends RefCounted
## One authoritative simulation tick. Scheduling phase derived from the saved World clock.
const NpcInjuries = preload("res://survival/npc_injuries.gd")
const NpcNeeds = preload("res://survival/npc_needs.gd")
const NpcObserver = preload("res://survival/npc_observer.gd")
const Defense = preload("res://shelter/npc_defense_policy.gd")
const RestPolicy = preload("res://shelter/npc_rest_policy.gd")
const Agriculture = preload("res://shelter/base_agriculture.gd")
const Power = preload("res://shelter/base_power.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Clock = preload("res://core/world_clock.gd")
const SurvivalSession = preload("res://survival/session.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Sense = preload("res://outbreak/infected_perception.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Terrain = preload("res://world/terrain.gd")
const Hordes = preload("res://outbreak/horde_groups.gd")
const Layout = preload("res://world/building_layout.gd")
const AI_INTERVAL: int = 6
const REGION_INTERVAL: int = 60
const FLEE_RANGE: int = 80
const PLAYER_PICK_RADIUS: int = 16
const KNOCKBACK_PIXELS: int = 4
const NPC_ROUTE_TARGET_LIMIT: int = 3
const DIRECTIONAL_DOT: float = 0.5
var clock: RefCounted
var registry: RefCounted
var regions: RefCounted
var controller: RefCounted
var _shelter_site: RefCounted
var _maintenance: RefCounted
var _power: RefCounted
var _agriculture: RefCounted
var escort: RefCounted
const Social = preload("res://living/social_state.gd")
var social: RefCounted
var _npc_observer: RefCounted
var _npc_resting: Dictionary = {}
var _npc_rest_selected: Dictionary = {}
var _npc_rest_used: bool = false
# Transient UI events, never saved or replayed.
var _npc_defenses: Dictionary = {}
var _npc_wounds: RefCounted
var _npc_medical_actions: Dictionary = {}
var _npc_medical_involved: Dictionary = {}
var _npc_bleeders: Array[int] = []
var _npc_farm_selected: Dictionary = {}
var _npc_farm_reserved: Dictionary = {}
var _npc_farm_actions: Dictionary = {}
var _npc_repair_selected: Dictionary = {}
var _npc_repair_reserved: Dictionary = {}
var _npc_repair_actions: Dictionary = {}
var _npc_supply_selected: Dictionary = {}
var _npc_supply_reserved: Dictionary = {}
var _npc_supply_actions: Dictionary = {}
var _npc_scouting: Dictionary = {}

func configure(world_clock: RefCounted, actors: RefCounted, regional: RefCounted, ai: RefCounted) -> bool:
	if clock != null or not world_clock is Clock or not actors is Registry or not regional is Regions or not ai is Controller:
		return false
	if actors.snapshot().is_empty() or not regional.owns_registry(actors) or not ai.owns_registry(actors) or ai.snapshot().is_empty():
		return false
	clock = world_clock
	registry = actors
	regions = regional
	controller = ai
	return true

func attach_social(model: RefCounted) -> bool:
	if social!=null or not model is Social or _agriculture==null or not _agriculture.has_community_board() or not model.owns_runtime(clock,registry,_agriculture.planting_orders()):
		return false
	social=model
	return true

func _social_work(id: int,skill: int) -> void:
	if social!=null:
		social.record_work(id,skill)

func _civilian_cycle() -> void:
	_npc_rest_selected.clear()
	_npc_defenses.clear()
	_npc_medical_actions.clear()
	_npc_medical_involved.clear()
	_npc_bleeders.clear()
	_npc_farm_selected.clear()
	_npc_farm_reserved.clear()
	_npc_farm_actions.clear()
	_npc_repair_selected.clear()
	_npc_repair_reserved.clear()
	_npc_repair_actions.clear()
	_npc_supply_selected.clear()
	_npc_supply_reserved.clear()
	_npc_supply_actions.clear()
	_npc_scouting.clear()
	if _maintenance != null:
		_maintenance.prune_worker_repair()
		_maintenance.prune_supply_bases()
		_maintenance.prune_scout_bases()
		if _agriculture!=null and _agriculture.has_community_board():
			_maintenance.prune_expeditions(_agriculture.planting_orders().member_base)
	if _agriculture != null and _agriculture.auto_has_cells():
		_agriculture.prune_auto_cells()
	var active: Array = registry.active_ids()
	if _npc_wounds != null:
		_npc_bleeders = _npc_wounds.bleeding_ids().filter(func(id: int) -> bool: return id in active)
	var views: Dictionary = {}
	var transformed: Array[int] = []
	for id in active:
		var view: Dictionary = registry.actor_view(id)
		views[id] = view
		if view["state"] == Registry.State.TRANSFORMED:
			transformed.append(id)
	# Preserve the exact active-ID order and live state recheck below,
	# but avoid scanning every non-infected actor for every civilian.
	for id in active:
		if id == registry.player_id():
			continue
		var actor: Dictionary = views[id]
		if actor["state"] != Registry.State.ROUTINE and actor["state"] != Registry.State.FLEE:
			continue
		var pixel: Vector2i = actor["pixel"]
		var nearest: int = 0
		var best: int = FLEE_RANGE * FLEE_RANGE + 1
		for other in transformed:
			var target: Dictionary = views[other]
			if registry.actor_view(other)["state"] != Registry.State.TRANSFORMED:
				continue
			var distance: int = (pixel - Vector2i(target["pixel"])).length_squared()
			if distance >= best:
				continue
			if registry.can_sense(pixel, actor["floor"], target["pixel"], target["floor"], FLEE_RANGE):
				best = distance
				nearest = other
		registry.set_threat(id, nearest != 0)
		if social!=null and social.survey_phase(id) in [Social.SURVEY_OUT,Social.SURVEY_WAIT] and (nearest!=0 or not _npc_expedition_reserve(id,false) or not _maintenance.scout_enabled(_agriculture.planting_orders().member_base(id))):
			social.survey_return(id)
		if _maintenance!=null and _agriculture!=null and _agriculture.has_community_board():
			var member: int=_agriculture.planting_orders().member_base(id)
			if _maintenance.expedition_phase(member,id)==Maintenance.EXP_OUT and (nearest!=0 or _npc_forage_base(id)==0 or not _npc_expedition_reserve(id,false)):
				_maintenance.request_expedition_return(member,id)
		if nearest != 0:
			if _maintenance!=null:
				_maintenance.scout_observe_danger(_npc_forage_base(id),id,nearest)
			if _npc_try_defense(id,active):
				continue
			if not _npc_seek_threat_cover(id,views):
				registry.steer(id, views[nearest]["pixel"])
		elif escort != null and (escort.members.has(id) or escort.contact == id):
			continue
		elif actor["floor"] == 0:
			if _npc_seek_medical(id):
				continue
			if _npc_seek_rest(id):
				continue
			if _npc_seek_ration(id):
				continue
			if social!=null and social.migration_target(id)!=0:
				_npc_migration_step(id)
				continue
			if social!=null and social.survey_phase(id)!=Social.SURVEY_IDLE:
				if _agriculture.planting_orders().busy(id):
					social.survey_return(id)
				_npc_social_survey_step(id)
				continue
			if _npc_seek_supply(id,true):
				continue
			if _npc_continue_expedition(id):
				continue
			if _npc_seek_repair_job(id):
				continue
			if _npc_start_social_survey(id):
				continue
			if _npc_seek_optional_work(id):
				continue
			if _npc_start_expedition(id) or _npc_seek_scout(id) or _npc_return_home(id):
				continue
			var chunk: Vector2i = actor["chunk"]
			if _agriculture != null:
				_shelter_routine(id,pixel,chunk)
			else:
				var offset := Vector2i(80 + (int(id) % 4) * 40, 32)
				registry.steer(id, chunk * Terrain.CHUNK_SIZE + offset)

	# Once per second, after immediate threat decisions, safe residents may
	# talk without replacing their real task or moving them into contact.
	if clock.tick_of_day()%Maintenance.REPORT_INTERVAL==0:
		_npc_share_reports(active)

func _npc_share_reports(active: Array) -> void:
	if _maintenance==null or _npc_observer==null or _agriculture==null or not _agriculture.has_community_board():
		return
	var groups: Dictionary={}
	for id in active:
		var base:=_npc_forage_base(id)
		if base==0 or not _maintenance.scout_report_eligible(base,id) or not _npc_farm_ready(id):
			continue
		var members: Array=groups.get(base,[])
		members.append(id)
		groups[base]=members
	var bases:=groups.keys()
	bases.sort()
	var epoch:=floori(float(clock.day_index()*Clock.TICKS_PER_DAY+clock.tick_of_day())/Maintenance.REPORT_INTERVAL)
	for base in bases:
		var members: Array=groups[base]
		if members.size()<2:
			continue
		members.sort()
		var used: Dictionary={}
		var count:=members.size()
		for i in range(count):
			var first: int=members[(i+epoch)%count]
			if used.has(first):
				continue
			var a: Dictionary=registry.actor_view(first)
			var attempts:=0
			# Rotate candidates as well as the starting member so a permanent
			# nearest neighbor cannot monopolize all successful exchanges.
			for j in range(count-1):
				var offset:=1+posmod(j+epoch,count-1)
				var second: int=members[(i+offset+epoch)%count]
				if used.has(second):
					continue
				var b: Dictionary=registry.actor_view(second)
				var dist: int=Vector2i(a["pixel"]).distance_squared_to(b["pixel"])
				if dist>Maintenance.REPORT_REACH*Maintenance.REPORT_REACH or not registry.can_sense(a["pixel"],0,b["pixel"],0,Maintenance.REPORT_REACH):
					continue
				attempts+=1
				if _maintenance.scout_exchange(base,first,second)>0:
					used[first]=true
					used[second]=true
					break
				if attempts>=Maintenance.REPORT_CONTACT_ATTEMPTS:
					break

# Ground routines derive their phase from the saved clock and actor ID.
# Every step still goes through the registry, including gate and wall checks.
func _shelter_routine(id: int, pixel: Vector2i, chunk: Vector2i) -> void:
	var phase := floori(float(clock.tick_of_day()+id*137)/480.0)
	if _agriculture != null and _agriculture.has_community_board():
		var orders: RefCounted = _agriculture.planting_orders()
		if orders.busy(id):
			return
		var bounds: Rect2i = orders.member_bounds(id)
		if bounds.has_area():
			var center := bounds.position*Terrain.TILE_SIZE + bounds.size*16
			var offset := Vector2i(mini(bounds.size.x*8,72),mini(bounds.size.y*8,48))
			var direction: Vector2i = [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN][phase%4]
			_walk_toward(id,pixel,center+direction*offset,2)
			return
	var origin := chunk*Terrain.CHUNK_SIZE
	var local := pixel-origin
	# Some civilians scout between sidewalks; others seek the ground-floor door.
	if id%3 == 0 or Layout.descriptor(chunk).is_empty():
		var waypoint := Vector2i(80+posmod(id*37+phase*96,336),80 if phase%2 == 0 else 64)
		_walk_toward(id,pixel,origin+waypoint,3)
	else:
		_walk_toward(id,pixel,origin+_shelter_waypoint(local,id,phase),4)

static func _shelter_waypoint(local: Vector2i, id: int, phase: int) -> Vector2i:
	var door := Layout.OFFSET + Vector2i((Layout.DOOR_LEFT+Layout.DOOR_RIGHT)>>1,Layout.SIZE.y)
	var approach := door+Vector2i(0,16)
	if Layout.inside(Vector2(local-Layout.OFFSET)):
		return door+Vector2i(32 if (phase+id)%2 == 0 else -32,-32-id%3*8)
	if absi(local.x-door.x) <= 8 and local.y >= door.y:
		return door-Vector2i(0,32)
	var left := Layout.OFFSET.x-16
	var right := Layout.OFFSET.x+Layout.SIZE.x+16
	if local.y < door.y and local.x > left and local.x < right:
		return Vector2i(left if local.x < door.x else right,local.y)
	if local.y < approach.y and (local.x <= left or local.x >= right):
		return Vector2i(local.x,approach.y)
	return approach

func _walk_toward(id: int, pixel: Vector2i, target: Vector2i, speed: int) -> void:
	var diff := target-pixel
	var x := Vector2i(clampi(diff.x,-speed,speed),0)
	var y := Vector2i(0,clampi(diff.y,-speed,speed))
	var horizontal := absi(diff.x) >= absi(diff.y)
	var first := x if horizontal else y
	var second := y if horizontal else x
	if first != Vector2i.ZERO and not registry.move_step(id,first) and second != Vector2i.ZERO:
		registry.move_step(id,second)

func tick(center: Vector2i) -> bool:
	if clock == null or not Terrain.valid_chunk(center):
		return false
	if clock.is_paused():
		return true
	if _maintenance != null:
		return false # Active Survival must advance through tick_survival.
	var previous_day: int = clock.day_index()
	if not clock.advance_ticks():
		return false
	return _shelter_day_boundary(previous_day) and _after_clock_tick(center)

func tick_survival(center: Vector2i, survival: RefCounted, activity: int, sheltered: bool, wet: bool, threatened: bool) -> bool:
	if clock == null or clock.is_paused() or not Terrain.valid_chunk(center) or not survival is SurvivalSession or not survival.owns_session(clock,registry):
		return false
	# Thermal profiles have a single cross-domain settlement contract. If
	# setup is incomplete, a tick would age the pack but skip the base
	# stock, energy or farm settlement. Reject before changing the clock.
	if survival.uses_thermal_profile() and (_shelter_site == null or _maintenance == null or _power == null or _agriculture == null):
		return false
	if _maintenance != null and (not survival.owns_maintenance(_maintenance) or not _maintenance.synchronized_with_clock()):
		return false
	if _power != null and (not survival.owns_power(_power) or not _power.synchronized_with_clock()):
		return false
	if _agriculture != null and (not survival.owns_agriculture(_agriculture) or not _agriculture.synchronized_with_clock()):
		return false
	var previous_day: int = clock.day_index()
	if not survival.step_world(activity,Terrain.SEED,sheltered,wet,threatened):
		return false
	if not _shelter_day_boundary(previous_day):
		return false
	if _agriculture != null and not _agriculture.synchronized_with_clock() and not _agriculture.process_day():
		return false
	# Settle a completed energy interval after ordinary midnight maintenance.
	if _power != null and not _power.synchronized_with_clock() and not _power.process_slot():
		return false
	var actor: Dictionary = registry.actor_view(registry.player_id())
	if actor["state"] == Registry.State.DEAD:
		regions.refresh()
		return true
	var hp: int = actor["health"]
	if not _after_clock_tick(center):
		return false
	actor = registry.actor_view(registry.player_id())
	if actor["state"] == Registry.State.ROUTINE and actor["health"] < hp:
		return survival.observe_hit()
	return true

func _after_clock_tick(center: Vector2i) -> bool:
	registry.sync_active(center)
	registry.advance_ticks(1)
	if _npc_wounds != null and not _npc_wounds.advance():
		return false
	var phase: int = clock.tick_of_day()
	if phase % AI_INTERVAL == 0:
		_civilian_cycle()
		controller.step(AI_INTERVAL)
		controller.resolve_attacks()
	if phase % REGION_INTERVAL == 0:
		regions.refresh()
	if _npc_observer != null and phase % AI_INTERVAL == 0:
		_npc_medical_cycle()
		var still_resting := _npc_validate_rest_selection()
		var completed: Dictionary = {}
		for id in still_resting:
			if _npc_resting.has(id):
				completed[id] = true
				var now: int = clock.day_index()*Clock.TICKS_PER_DAY+clock.tick_of_day()
				if _npc_wounds != null and _npc_observer.completed_sleep(id,registry.actor_view(id),true,now):
					_npc_wounds.recover(id,AI_INTERVAL)
		if not _npc_observer.observe(clock,registry,completed,_remote_member if _maintenance != null and _maintenance.has_independent() else Callable(),social.caution if social!=null else Callable()):
			return false
		_npc_resting = still_resting
		for id in _npc_resting.keys():
			var entry: Dictionary = _npc_observer.view(id)
			if entry.is_empty() or not RestPolicy.wants_rest(entry["values"],true):
				_npc_resting.erase(id)
		_npc_commit_repair_jobs()
		_npc_commit_farm_jobs()
		_npc_commit_supply_jobs()
		_npc_ration_cycle()
		if phase % REGION_INTERVAL == 0 and _maintenance != null and _maintenance.has_independent() and _agriculture.has_community_board():
			_remote_work_cycle()
		if social!=null and phase%Social.SAMPLE_INTERVAL==0 and not social.sample(_npc_observer,escort.contact if escort!=null else 0,_social_safe,_maintenance,_social_membership_free):
			return false
	return true

# Only idle community members can forage. The same gate is used for
# movement and final debit. Conversation/escort/planting and danger win.
func _npc_forage_base(id: int) -> int:
	if _npc_observer == null or _agriculture == null or not _agriculture.has_community_board():
		return 0
	var board: RefCounted = _agriculture.planting_orders()
	if board.busy(id) or (escort != null and (escort.members.has(id) or escort.contact == id)):
		return 0
	return board.member_base(id)

# Only current party allies or residents of the same live claim. Neither a
# stranger nor a resident of another base is implicitly a party member.
func _npc_defense_allies(id: int) -> Array[int]:
	var allies: Array[int] = []
	if _npc_observer == null or _agriculture == null or not _agriculture.has_community_board():
		return allies
	var board: RefCounted = _agriculture.planting_orders()
	if board.busy(id) or (escort != null and escort.contact == id):
		return allies
	if escort != null and escort.members.has(id):
		allies.append(registry.player_id())
		for other in escort.members:
			if other != id:
				allies.append(other)
	var bounds: Rect2i = board.member_bounds(id)
	if bounds.has_area():
		var scope := Maintenance.RationRoute.bounds_pixels(bounds)
		var actor: Dictionary = registry.actor_view(id)
		if scope.has_point(actor["pixel"]):
			for other in board.members_at(board.member_base(id)):
				var candidate: Dictionary = registry.actor_view(other)
				if other != id and not candidate.is_empty() and scope.has_point(candidate["pixel"]) and not allies.has(other):
					allies.append(other)
	allies.sort()
	return allies

func _npc_try_defense(id: int,active: Array) -> bool:
	if _npc_observer == null or (_npc_wounds != null and _npc_wounds.bleeding(id)>0) or not Defense.ready(registry.actor_view(id),_npc_observer.view(id)):
		return false
	var allies := _npc_defense_allies(id)
	if allies.is_empty():
		return false
	var selected := Defense.select(registry,id,allies,active)
	if selected.is_empty() or not registry.attack(id,selected["enemy"]):
		return false
	_npc_defenses[id] = selected
	# Keep FLEE so existing escort and worker schedulers cannot move or plant
	# in the same decision interval. They resume the preserved order on safety.
	return true

func npc_defenses() -> Dictionary:
	return _npc_defenses.duplicate(true)

## Medical eligibility is distinct from the resource transaction. Base
## residents may seek supplies; escorts respect explicit movement orders
## and perform opportunistic aid only when already at the medical source.
func _npc_medical_base(id: int) -> int:
	if _npc_wounds == null or _agriculture == null or not _agriculture.has_community_board() or id == registry.player_id():
		return -1
	var board: RefCounted = _agriculture.planting_orders()
	if board.member_bounds(id).has_area():
		return board.member_base(id)
	if escort != null and escort.members.has(id):
		return _maintenance.medical_base_at(id)
	return -1

func _npc_medical_related(helper: int,patient: int,base: int) -> bool:
	if base < 0 or _npc_medical_base(helper) != base or _npc_medical_base(patient) != base:
		return false
	if helper == patient:
		return true
	if escort != null and escort.members.has(helper) and escort.members.has(patient):
		return true
	var board: RefCounted = _agriculture.planting_orders()
	return base > 0 and board.member_base(helper) == base and board.member_base(patient) == base

func _npc_medical_helper(id: int,patient: int) -> bool:
	if _npc_medical_involved.has(id) or (escort != null and escort.contact == id) or _agriculture.planting_orders().busy(id) or not _npc_resource_safe(id):
		return false
	if id == patient:
		return true # A critical or wounded actor may still treat its OWN bleed.
	if _npc_wounds.bleeding(id) != 0 or registry.actor_view(id)["health"] <= Defense.WOUNDED:
		return false
	var entry: Dictionary = _npc_observer.view(id)
	if entry.is_empty():
		return false
	var values: Vector4i = entry["values"]
	return values.x < NpcNeeds.RATION_TRIGGER and values.y < NpcNeeds.RATION_TRIGGER and values.z > Defense.MIN_ENERGY and values.w > Defense.MIN_ENERGY

func _npc_seek_medical(id: int) -> bool:
	if _npc_bleeders.is_empty():
		return false
	var base := _npc_forage_base(id)
	if base == 0 or not _npc_resource_safe(id):
		return false
	var self_care: bool = _npc_wounds.bleeding(id)>0
	if not _npc_medical_helper(id,id if self_care else 0):
		return false
	var attempts: int = 0
	var actor: Dictionary = registry.actor_view(id)
	for target in _maintenance.medical_sources(base,id):
		if not self_care:
			var needed := false
			for patient in _npc_bleeders:
				if patient == id or not _npc_medical_related(id,patient,base) or not _npc_resource_safe(patient) or not _maintenance.medical_access(base,patient,target):
					continue
				var other: Dictionary = registry.actor_view(patient)
				if registry.can_sense(actor["pixel"],0,other["pixel"],other["floor"],FLEE_RANGE):
					needed = true
					break
			if not needed:
				continue
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		var route: Dictionary = _maintenance.medical_route(base,id,target)
		if route.get("status") == "access":
			return true
		if route.get("status") == "walking" and registry.move_step(id,route["delta"]):
			return true
	return false

func _npc_medical_cycle() -> void:
	if _npc_wounds == null:
		return
	var patients: Array[int] = _npc_wounds.bleeding_ids()
	if patients.is_empty():
		return
	var active: Array = registry.active_ids()
	patients = patients.filter(func(id: int) -> bool: return id in active)
	patients.sort_custom(func(a: int,b: int) -> bool:
		var sa: int = _npc_wounds.bleeding(a)
		var sb: int = _npc_wounds.bleeding(b)
		var ha: int = registry.actor_view(a)["health"]
		var hb: int = registry.actor_view(b)["health"]
		return sa > sb or (sa == sb and (ha < hb or (ha == hb and a < b))))
	for patient in patients:
		var base := _npc_medical_base(patient)
		if base < 0 or _npc_medical_involved.has(patient) or not _npc_resource_safe(patient):
			continue
		var patient_actor: Dictionary = registry.actor_view(patient)
		var candidates: Array = active.duplicate()
		candidates.erase(patient)
		candidates.append(patient) # Prefer real assistance over self-care.
		for helper in candidates:
			if not _npc_medical_related(helper,patient,base) or not _npc_medical_helper(helper,patient):
				continue
			var helper_actor: Dictionary = registry.actor_view(helper)
			if not registry.can_sense(helper_actor["pixel"],helper_actor["floor"],patient_actor["pixel"],patient_actor["floor"],Maintenance.MEDICAL_ALLY_REACH):
				continue
			var treated := false
			for target in _maintenance.medical_sources(base,helper):
				if not _maintenance.medical_access(base,helper,target) or not _maintenance.medical_access(base,patient,target):
					continue
				if _npc_wounds.treat(patient,_maintenance.consume_medical_bandage.bind(base,helper,patient,target)):
					_npc_medical_actions[helper] = patient
					if social!=null:
						social.record_aid(helper,patient)
					_npc_medical_involved[helper] = true
					_npc_medical_involved[patient] = true
					treated = true
					break
			if treated:
				break

func npc_medical_actions() -> Dictionary:
	return _npc_medical_actions.duplicate()

func npc_injury_view(id: int) -> Dictionary:
	return {} if _npc_wounds == null else _npc_wounds.view(id)

func npc_injury_used() -> bool:
	return _npc_wounds != null and _npc_wounds.used()

func npc_injury_checkpoint() -> Dictionary:
	return {} if _npc_wounds == null else _npc_wounds.checkpoint()

func restore_npc_injuries(data: Dictionary) -> bool:
	return _npc_wounds != null and _npc_wounds.restore(data)

# Community autonomy is opt-in per soil cell. The manual order board,
# danger, medical care, rest, rations and explicit party orders all win.
func _npc_farm_ready(id: int) -> bool:
	if _npc_medical_involved.has(id) or (_npc_wounds != null and _npc_wounds.bleeding(id)>0) or not _npc_resource_safe(id):
		return false
	var actor: Dictionary = registry.actor_view(id)
	var entry: Dictionary = _npc_observer.view(id)
	if actor.get("health",0)<=Defense.WOUNDED or entry.is_empty():
		return false
	var v: Vector4i = entry["values"]
	return v.x<NpcNeeds.RATION_TRIGGER and v.y<NpcNeeds.RATION_TRIGGER and v.z>RestPolicy.REST_START and v.w>Defense.MIN_ENERGY


# Urgent structural work follows survival and explicit orders, before farming.
func _npc_seek_repair_job(id: int) -> bool:
	if _maintenance == null:
		return false
	var base := _npc_forage_base(id)
	if base == 0 or not _maintenance.worker_repair_enabled(base) or not _npc_farm_ready(id):
		return false
	var attempts := 0
	for job in _maintenance.worker_repair_jobs(base,id,_npc_repair_reserved):
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		var cell: Vector3i = job["cell"]
		if _maintenance.worker_repair_access(base,cell,id):
			_npc_repair_reserved[cell] = id
			_npc_repair_selected[id] = {"base":base,"cell":cell}
			return true
		var route: Dictionary = _maintenance.worker_repair_route(base,id,cell)
		if route.get("status") == "walking" and registry.move_step(id,route["delta"]):
			_npc_repair_reserved[cell] = id
			return true
	return false

func _npc_commit_repair_jobs() -> void:
	for id in _npc_repair_selected:
		var row: Dictionary = _npc_repair_selected[id]
		if _npc_forage_base(id) != row["base"] or not _npc_farm_ready(id) or _npc_resting.has(id):
			continue
		if _maintenance.commit_worker_repair(row["base"],row["cell"],id):
			_npc_repair_actions[id] = row.duplicate()
			_social_work(id,Social.Skill.REPAIR)

func npc_repair_actions() -> Dictionary:
	return _npc_repair_actions.duplicate(true)

func _npc_seek_optional_work(id: int) -> bool:
	var logistics_first: bool = social!=null and social.prefers_logistics(id)
	if logistics_first:
		return _npc_seek_supply(id,false) or _npc_seek_farm_job(id)
	return _npc_seek_farm_job(id) or _npc_seek_supply(id,false)

func _npc_seek_farm_job(id: int) -> bool:
	if _agriculture == null or not _agriculture.auto_has_cells():
		return false
	var base := _npc_forage_base(id)
	if base == 0 or not _npc_farm_ready(id):
		return false
	var attempts := 0
	for job in _agriculture.auto_jobs(base,id,_npc_farm_reserved):
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		if _agriculture.auto_job_access(base,id,job):
			_npc_farm_reserved[job["cell"]] = id
			_npc_farm_selected[id] = {"base":base,"job":job}
			return true
		var route: Dictionary = _agriculture.auto_job_route(base,id,job)
		if route.get("status") == "walking" and registry.move_step(id,route["delta"]):
			_npc_farm_reserved[job["cell"]] = id
			return true
	return false

func _npc_commit_farm_jobs() -> void:
	# A route never itself performs a task. Revalidate after combat, wound
	# care and needs update; ordered synchronous debits cannot double spend.
	for id in _npc_farm_selected:
		var row: Dictionary = _npc_farm_selected[id]
		if _npc_forage_base(id) != row["base"] or not _npc_farm_ready(id) or _npc_resting.has(id):
			continue
		if _agriculture.commit_auto_job(row["base"],id,row["job"]):
			_npc_farm_actions[id] = row["job"].duplicate()
			_social_work(id,Social.Skill.FARMING)

func npc_farm_actions() -> Dictionary:
	return _npc_farm_actions.duplicate(true)

func _npc_seek_threat_cover(id: int,views: Dictionary) -> bool:
	var base := _npc_forage_base(id)
	if base == 0:
		return false
	var route: Dictionary = _maintenance.rest_route(base,id,true)
	if route.get("status") != "walking":
		return false
	var origin: Vector2i = registry.actor_view(id)["pixel"]
	var destination: Vector2i = origin + route["delta"]
	# Never move closer to a currently perceived threat in order to enter
	# a shelter. Fallback remains the existing immediate flee behavior.
	for other in views:
		var target: Dictionary = views[other]
		var pixel: Vector2i = target["pixel"]
		if target["state"] == Registry.State.TRANSFORMED and registry.can_sense(origin,0,pixel,target["floor"],FLEE_RANGE) and (destination-pixel).length_squared() < (origin-pixel).length_squared():
			return false
	return registry.move_step(id,route["delta"])

func _npc_seek_rest(id: int) -> bool:
	var base := _npc_forage_base(id)
	if base == 0 or (_npc_wounds != null and _npc_wounds.bleeding(id)>0):
		return false
	var entry: Dictionary = _npc_observer.view(id)
	if entry.is_empty() or not RestPolicy.wants_rest(entry["values"],_npc_resting.has(id)) or not _npc_resource_safe(id):
		return false
	if _maintenance.rest_covered(base,id):
		_npc_rest_selected[id] = registry.actor_view(id)["health"]
		return true
	var route: Dictionary = _maintenance.rest_route(base,id,false)
	return route.get("status") == "walking" and registry.move_step(id,route["delta"])

func _npc_validate_rest_selection() -> Dictionary:
	var selected := {}
	for id in _npc_rest_selected:
		var base := _npc_forage_base(id)
		if base == 0 or _npc_medical_involved.has(id) or (_npc_wounds != null and _npc_wounds.bleeding(id)>0) or not _npc_resource_safe(id) or not _maintenance.rest_covered(base,id) or registry.actor_view(id)["health"] != _npc_rest_selected[id]:
			continue
		selected[id] = true
		_npc_rest_used = true
	return selected

func npc_is_resting(id: int) -> bool:
	return _npc_resting.has(id)

func npc_rest_used() -> bool:
	return _npc_rest_used

func npc_rest_ids() -> Array[int]:
	var result: Array[int] = []
	for id in _npc_resting:
		var actor: Dictionary = registry.actor_view(id)
		if not actor.is_empty() and actor["state"] in [Registry.State.ROUTINE,Registry.State.FLEE]:
			result.append(id)
	result.sort()
	return result

func restore_npc_rest(ids: Array) -> bool:
	if _npc_observer == null or ids.size() > Registry.MAX_ENTITIES:
		return false
	var sampled: Dictionary = {}
	for row in _npc_observer.checkpoint(registry).get("records",[]):
		sampled[row["id"]] = row
	var candidate := {}
	var previous: int = 0
	for id in ids:
		if typeof(id) != TYPE_INT or id <= previous or not sampled.has(id):
			return false
		var row: Dictionary = sampled[id]
		if row["tick"] < 0 or not row["active"] or not RestPolicy.covered(row["pixel"],row["floor"]) or not RestPolicy.wants_rest(Vector4i(row["hunger"],row["thirst"],row["energy"],row["stamina"]),true):
			return false
		candidate[id] = true
		previous = id
	_npc_resting = candidate
	_npc_rest_used = true
	return true

func _npc_seek_ration(id: int) -> bool:
	var base := _npc_forage_base(id)
	if base == 0:
		return false
	var attempts := 0
	for category in _npc_observer.ration_categories(id):
		for target in _maintenance.ration_sources(base,id,category):
			if attempts >= NPC_ROUTE_TARGET_LIMIT:
				break
			attempts += 1
			var route: Dictionary = _maintenance.ration_route(base,id,target)
			if route.get("status") == "access":
				return true
			if route.get("status") == "walking" and registry.move_step(id,route["delta"]):
				return true
	return false

# Survival and immediate threat responses run first; no concurrent
# autonomous procurement or work while a migration plan is active.
func _npc_migration_step(id: int) -> void:
	if not _social_membership_free(id) or not _social_safe(id):
		return
	var target: int=social.migration_target(id)
	var origin: int=_agriculture.planting_orders().member_base(id)
	var route: Dictionary=_maintenance.migration_route(origin,absi(target),id,target<0)
	if route.get("status")=="walking":
		registry.move_step(id,route["delta"])

func _npc_return_home(id: int) -> bool:
	# Return after valid external procurement opportunities are evaluated.
	var base := _npc_forage_base(id)
	if base == 0:
		return false
	var home: Dictionary = _maintenance.ration_return_target(base,id)
	if not home.is_empty():
		var route: Dictionary = _maintenance.ration_route(base,id,home)
		if route.get("status") == "walking" and registry.move_step(id,route["delta"]):
			return true
	return false

func _npc_resource_safe(id: int) -> bool:
	var actor: Dictionary = registry.actor_view(id)
	if actor.is_empty() or actor["state"] != Registry.State.ROUTINE:
		return false
	for other in registry.active_ids():
		var target: Dictionary = registry.actor_view(other)
		if target["state"] == Registry.State.TRANSFORMED and (Vector2i(actor["pixel"])-Vector2i(target["pixel"])).length_squared() <= FLEE_RANGE*FLEE_RANGE and registry.can_sense(actor["pixel"],actor["floor"],target["pixel"],target["floor"],FLEE_RANGE):
			return false
	return true

func _npc_ration_cycle() -> void:
	for id in registry.active_ids():
		var base := _npc_forage_base(id)
		if base == 0 or _npc_resting.has(id) or _npc_medical_involved.has(id) or _npc_farm_actions.has(id) or _npc_repair_actions.has(id) or _npc_supply_actions.has(id):
			continue
		var categories: Array = _npc_observer.ration_categories(id)
		if categories.is_empty() or not _npc_resource_safe(id):
			continue
		var consumed := false
		var actor: Dictionary = registry.actor_view(id)
		for category in categories:
			for target in _maintenance.ration_sources(base,id,category):
				if not registry.can_sense(actor["pixel"],actor["floor"],target["pixel"],0,Maintenance.RationRoute.ACCESS):
					continue
				var debit: Callable
				if target["source"] == 0:
					debit = _maintenance.consume_worker_ration.bind(base,id,target["item"])
				else:
					debit = _maintenance.consume_worker_cache.bind(base,id,target["source"],target["item"])
				if _npc_observer.consume_ration(id,target["item"],debit,social.caution(id) if social!=null else -1):
					consumed = true
					break
			if consumed:
				break

# Coarse steps use the same movement and transactions as active workers.
# No route enters a different chunk or a potentially streamed region.
func _remote_member(id: int) -> bool:
	return _maintenance != null and _maintenance.is_independent(_npc_forage_base(id))

func _remote_step(id: int,route: Dictionary) -> bool:
	if route.get("status") != "walking" or not registry.outside_active_region(id):
		return false
	var actor: Dictionary = registry.actor_view(id)
	var delta: Vector2i = route["delta"]
	if Terrain.chunk_at(Vector2(actor["pixel"]+delta)) != actor["chunk"]:
		return false
	return registry.move_step(id,delta)

func _remote_repair(base: int,id: int,reserved: Dictionary) -> bool:
	var attempts := 0
	for job in _maintenance.worker_repair_jobs(base,id,reserved,true):
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		var cell: Vector3i = job["cell"]
		if _maintenance.commit_worker_repair(base,cell,id,true):
			_social_work(id,Social.Skill.REPAIR)
			reserved[cell] = id
			return true
		if _remote_step(id,_maintenance.worker_repair_route(base,id,cell,true)):
			reserved[cell] = id
			return true
	return false

func _remote_farm(base: int,id: int,reserved: Dictionary) -> bool:
	if not _agriculture.auto_has_cells():
		return false
	var attempts := 0
	for job in _agriculture.auto_jobs(base,id,reserved,true):
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		if _agriculture.commit_auto_job(base,id,job,true):
			_social_work(id,Social.Skill.FARMING)
			reserved[job["cell"]] = id
			return true
		if _remote_step(id,_agriculture.auto_job_route(base,id,job,true)):
			reserved[job["cell"]] = id
			return true
	return false

func _social_safe(id: int) -> bool:
	if not _npc_resource_safe(id):
		return false
	return not registry.outside_active_region(id) or regions.region(registry.actor_view(id)["chunk"]).get("transformed",1)==0

# Membership changes may not interrupt a player conversation/escort,
# delegated task, injury/rest, cargo or a live expedition.
func _social_membership_free(id: int,include_survey: bool = true) -> bool:
	if _maintenance==null or _agriculture==null or registry.outside_active_region(id):
		return false
	var board: RefCounted=_agriculture.planting_orders()
	if board.busy(id) or (escort!=null and (escort.members.has(id) or escort.contact==id)):
		return false
	if include_survey and social!=null and social.survey_phase(id)!=Social.SURVEY_IDLE:
		return false
	if not _maintenance.supply_cargo(id).is_empty() or _maintenance.expedition_phase(board.member_base(id),id)!=Maintenance.EXP_IDLE:
		return false
	return not _npc_resting.has(id) and not _npc_medical_involved.has(id) and (_npc_wounds==null or _npc_wounds.bleeding(id)==0)

func _remote_optional_work(base: int,id: int,cells: Dictionary,sources: Dictionary) -> bool:
	if social!=null and social.prefers_logistics(id):
		return _remote_supply(base,id,sources) or _remote_farm(base,id,cells)
	return _remote_farm(base,id,cells) or _remote_supply(base,id,sources)

func _remote_supply(base: int,id: int,reserved: Dictionary) -> bool:
	var attempts := 0
	for target in _maintenance.supply_sources(base,id,reserved,true):
		if attempts >= NPC_ROUTE_TARGET_LIMIT:
			break
		attempts += 1
		if _maintenance.commit_supply_pickup(base,id,target,true) or _remote_step(id,_maintenance.supply_pickup_route(base,id,target,true)):
			reserved[target["source"]] = id
			return true
	return false

# Existing observation advances physiology once for everyone. The remote
# path only settles paid actions; it never advances life/clock a second time.
func _remote_work_cycle() -> void:
	var cells := {}
	var sources := {}
	for id in registry.all_ids():
		if not registry.outside_active_region(id):
			continue
		var base := _npc_forage_base(id)
		if not _maintenance.is_independent(base):
			continue
		var actor: Dictionary = registry.actor_view(id)
		# Counts refreshed this interval; no artificial safe regions.
		if regions.region(actor["chunk"]).get("transformed",1) != 0 or not _npc_resource_safe(id):
			continue
		var consumed := false
		var categories: Array = _npc_observer.ration_categories(id)
		for category in categories:
			var item: String = _maintenance.remote_ration(base,id,category)
			if not item.is_empty() and _npc_observer.consume_ration(id,item,_maintenance.consume_remote_ration.bind(base,id,category,item),social.caution(id) if social!=null else -1):
				consumed = true
				break
		if consumed:
			continue
		if not categories.is_empty():
			if social==null or (social.migration_target(id)==0 and social.survey_phase(id)==Social.SURVEY_IDLE):
				_remote_step(id,_maintenance.remote_home_route(base,id))
			continue
		if social!=null and (social.migration_target(id)!=0 or social.survey_phase(id)!=Social.SURVEY_IDLE):
			continue
		if not _npc_farm_ready(id):
			continue
		# A carrier returns before producing or acquiring a second unit.
		if not _maintenance.supply_cargo(id).is_empty():
			var target: Dictionary = _maintenance.supply_deposit_target(base,id,true)
			if not target.is_empty():
				if _maintenance.commit_supply_deposit(base,id,true):
					_social_work(id,Social.Skill.LOGISTICS)
				else:
					_remote_step(id,_maintenance.ration_route(base,id,target,true))
			continue
		if _remote_repair(base,id,cells) or _remote_optional_work(base,id,cells,sources):
			continue
		# A worker without work returns to the real community.
		if not _maintenance.worker_inside(base,id):
			_remote_step(id,_maintenance.remote_home_route(base,id))

func groups() -> Array:
	if registry == null:
		return []
	return Hordes.groups(registry, 24, 2)

func player_attack_at(cursor: Vector2i) -> bool:
	return player_attack_result(cursor)["status"] == "hit"

func player_attack_result(cursor: Vector2i, directional: bool = false, knockback: bool = false) -> Dictionary:
	# Selection accepts the visible 64 px sprite body, not only the foot anchor.
	# Range, floor, walls, damage and cooldown remain authoritative in Registry.
	if clock == null or clock.is_paused() or not Movement.in_world(cursor):
		return {"status": "unavailable"}
	var id: int = registry.player_id()
	if id == 0:
		return {"status": "unavailable"}
	var actor: Dictionary = registry.actor_view(id)
	if actor["state"] != Registry.State.ROUTINE or not registry.combat_configured():
		return {"status": "unavailable"}
	if actor["cooldown"] != 0:
		return {"status": "cooldown", "remaining": actor["cooldown"]}
	var origin: Vector2i = actor["pixel"]
	var selected: int = 0
	var best: int = 2147483647
	var target: Dictionary = {}
	var aim := Vector2(cursor-origin).normalized()
	for other in registry.active_ids():
		var candidate: Dictionary = registry.actor_view(other)
		if candidate["state"] != Registry.State.TRANSFORMED or candidate["floor"] != actor["floor"]:
			continue
		var pixel: Vector2i = candidate["pixel"]
		var offset := cursor - pixel
		var distance: int
		if directional:
			var delta := Vector2(pixel-origin)
			if aim.is_zero_approx() or delta.length_squared() > registry.player_combat_reach()*registry.player_combat_reach():
				continue
			if not delta.is_zero_approx() and aim.dot(delta.normalized()) < DIRECTIONAL_DOT:
				continue
			if not registry.can_sense(origin,actor["floor"],pixel,candidate["floor"],registry.player_combat_reach()):
				continue
			distance = (pixel-origin).length_squared()
		else:
			# Approximate the visible atlas body, preserving foot tolerance.
			if not Rect2i(-24,-48,49,53).has_point(offset) and offset.length_squared() > PLAYER_PICK_RADIUS * PLAYER_PICK_RADIUS:
				continue
			distance = (offset - Vector2i(0,-24)).length_squared()
		if distance >= best:
			continue
		best = distance
		selected = other
		target = candidate
	if selected == 0:
		return {"status": "no_target", "origin": origin, "target": cursor}
	var pixel: Vector2i = target["pixel"]
	var result := {"status": "out_of_range", "id": selected, "origin": origin, "target": pixel,
		"distance": sqrt(float((pixel-origin).length_squared())), "reach": registry.player_combat_reach()}
	if (pixel-origin).length_squared() > registry.player_combat_reach() * registry.player_combat_reach():
		return result
	if not registry.can_sense(origin,actor["floor"],pixel,target["floor"],registry.player_combat_reach()):
		result["status"] = "blocked"
		return result
	if not registry.attack(id,selected):
		result["status"] = "unavailable"
		return result
	var after: Dictionary = registry.actor_view(selected)
	result["status"] = "hit"
	result["damage"] = target["health"] - after["health"]
	result["health"] = after["health"]
	result["knockback"] = 0
	if knockback and after["state"] == Registry.State.TRANSFORMED:
		result["knockback"] = _push_infected(selected, origin, pixel)
	return result

func _push_infected(id: int, origin: Vector2i, pixel: Vector2i) -> int:
	# Immediate bounded cardinal displacement, authoritative swept collision.
	# No forced movement after a kill; no extra damage or extra attack.
	var delta := pixel-origin
	if delta == Vector2i.ZERO:
		return 0
	var direction := Vector2i(signi(delta.x),0) if absi(delta.x) >= absi(delta.y) else Vector2i(0,signi(delta.y))
	for length in range(KNOCKBACK_PIXELS,0,-1):
		if registry.move_infected_step(id,direction*length):
			return length
	return 0

# Opt-in runtime configuration; legacy modes keep the original geometry.
func attach_shelter(site: RefCounted) -> bool:
	if clock == null or _shelter_site != null or not registry.attach_shelter(site):
		return false
	_shelter_site = site
	return true

func _shelter_day_boundary(previous_day: int) -> bool:
	if _shelter_site == null or clock.day_index() == previous_day:
		return true
	# Called only after the one authoritative tick; one day at midnight.
	if clock.day_index() != previous_day+1:
		return false
	if _maintenance != null:
		return _maintenance.process_day()
	return _shelter_site.wear_days(1)

func owns_shelter(site: RefCounted) -> bool:
	return _shelter_site != null and _shelter_site == site

# Replaces the ordinary daily wear path, never runs alongside it.
func attach_maintenance(upkeep: RefCounted, survival: RefCounted) -> bool:
	if _shelter_site == null or _maintenance != null or not upkeep is Maintenance or not survival is SurvivalSession:
		return false
	if not survival.owns_session(clock,registry) or not survival.owns_maintenance(upkeep) or not upkeep.owns_runtime(clock,registry,_shelter_site) or upkeep.snapshot().is_empty():
		return false
	_maintenance = upkeep
	return true

func owns_maintenance(upkeep: RefCounted) -> bool:
	return _maintenance != null and _maintenance == upkeep

func attach_power(grid: RefCounted, survival: RefCounted) -> bool:
	if _maintenance == null or _power != null or not grid is Power or not survival is SurvivalSession:
		return false
	if not survival.owns_session(clock,registry) or not survival.owns_maintenance(_maintenance) or not survival.owns_power(grid) or not grid.owns_runtime(clock,_maintenance) or grid.snapshot().is_empty():
		return false
	_power = grid
	return true

func owns_power(grid: RefCounted) -> bool:
	return _power != null and _power == grid

func attach_agriculture(farm: RefCounted, survival: RefCounted) -> bool:
	if _maintenance == null or _agriculture != null or not farm is Agriculture or not survival is SurvivalSession:
		return false
	if not survival.owns_session(clock,registry) or not survival.owns_maintenance(_maintenance) or not survival.owns_agriculture(farm) or not farm.owns_runtime(clock,_maintenance,_shelter_site) or farm.snapshot().is_empty():
		return false
	# Observation is opt-in for Shelter; legacy modes stay unchanged.
	var observer := NpcObserver.new()
	if not observer.observe(clock,registry):
		return false
	var wounds := NpcInjuries.new()
	if not wounds.configure(clock,registry):
		return false
	if not _maintenance.bind_repair_membership(_npc_forage_base):
		return false
	_npc_wounds = wounds
	_npc_observer = observer
	_agriculture = farm
	return true

func owns_agriculture(farm: RefCounted) -> bool:
	return _agriculture != null and _agriculture == farm

func npc_needs_view(id: int) -> Dictionary:
	return {} if _npc_observer == null else _npc_observer.view(id)

func npc_needs_checkpoint() -> Dictionary:
	return {} if _npc_observer == null else _npc_observer.checkpoint(registry)

func restore_npc_needs(data: Dictionary) -> bool:
	return _npc_observer != null and _npc_observer.restore_checkpoint(data,clock,registry)

# R6c: committed cargo returns before other community work; gathering
# new resources is lower priority than authorized repair and farming.
func _npc_seek_supply(id: int,carrying_only: bool) -> bool:
	if _maintenance == null:
		return false
	var base := _npc_forage_base(id)
	if base == 0:
		return false
	var cargo: Dictionary = _maintenance.supply_cargo(id)
	if carrying_only:
		if cargo.is_empty() or cargo["base"]!=base or not _npc_farm_ready(id):
			return false
		var home: Dictionary = _maintenance.supply_deposit_target(base,id)
		if home.is_empty():
			return false
		var route: Dictionary = _maintenance.ration_route(base,id,home)
		if route.get("status")=="access":
			_npc_supply_selected[id]={"base":base,"deposit":true}
			return true
		return route.get("status")=="walking" and registry.move_step(id,route["delta"])
	if not cargo.is_empty() or _maintenance.supply_mark_count(base)==0 or not _npc_farm_ready(id):
		return false
	_maintenance.scout_observe(base,id)
	var attempts := 0
	for target in _maintenance.supply_sources(base,id,_npc_supply_reserved):
		if attempts>=NPC_ROUTE_TARGET_LIMIT:
			break
		attempts+=1
		var route: Dictionary = _maintenance.supply_pickup_route(base,id,target)
		if route.get("status")=="access":
			_npc_supply_reserved[target["source"]]=id
			_npc_supply_selected[id]={"base":base,"deposit":false,"target":target}
			return true
		if route.get("status")=="walking" and registry.move_step(id,route["delta"]):
			_npc_supply_reserved[target["source"]]=id
			return true
	return false

func _npc_commit_supply_jobs() -> void:
	for id in _npc_supply_selected:
		var row: Dictionary = _npc_supply_selected[id]
		if _npc_forage_base(id)!=row["base"] or not _npc_farm_ready(id) or _npc_resting.has(id):
			continue
		if row["deposit"]:
			var cargo: Dictionary = _maintenance.supply_cargo(id)
			if _maintenance.commit_supply_deposit(row["base"],id):
				cargo["action"]="deposit"
				_npc_supply_actions[id]=cargo
				_social_work(id,Social.Skill.LOGISTICS)
		elif _maintenance.commit_supply_pickup(row["base"],id,row["target"]):
			var cargo: Dictionary = _maintenance.supply_cargo(id)
			cargo["action"]="pickup"
			_npc_supply_actions[id]=cargo

func npc_supply_actions() -> Dictionary:
	return _npc_supply_actions.duplicate(true)

func _npc_seek_scout(id: int) -> bool:
	if _maintenance==null:
		return false
	var base := _npc_forage_base(id)
	if base==0 or not _maintenance.scout_enabled(base) or not _npc_farm_ready(id):
		return false
	if _maintenance.supply_mark_count(base)==0:
		_maintenance.scout_observe(base,id)
	var route: Dictionary=_maintenance.scout_route(base,id)
	if route.get("status")=="walking" and registry.move_step(id,route["delta"]):
		_npc_scouting[id]=route["mode"]
		return true
	if route.get("status")=="access" and route.get("mode")=="scout":
		_npc_scouting[id]="observe"
		return true
	return false

func npc_scouting(id: int) -> String:
	return _npc_scouting.get(id,"")


# R7c: higher reserve at departure than the withdrawal threshold. The
# expedition scheduler never supersedes immediate survival and explicit orders.
func _npc_expedition_reserve(id: int,departure: bool) -> bool:
	if not _npc_farm_ready(id):
		return false
	var actor: Dictionary=registry.actor_view(id)
	var v: Vector4i=_npc_observer.view(id)["values"]
	var maximum:=Clock.TICKS_PER_DAY
	if departure:
		return actor["health"]>=90 and v.x<maximum*50/100 and v.y<maximum*50/100 and v.z>=maximum*70/100 and v.w>=maximum*60/100
	return actor["health"]>80 and v.x<maximum*75/100 and v.y<maximum*75/100 and v.z>maximum*55/100 and v.w>maximum*40/100

# Social exploration is a sampled optional work choice. Urgent repairs,
# survival, explicit orders, cargo and existing expeditions precede departure.
func _npc_start_social_survey(id: int) -> bool:
	if social==null or _maintenance==null or _npc_observer==null or clock.tick_of_day()%Social.CONTACT_INTERVAL!=0 or not _npc_expedition_reserve(id,true):
		return false
	if not social.start_survey(id,_npc_observer,_social_safe,_social_membership_free,_maintenance):
		return false
	_npc_social_survey_step(id)
	return true

func _npc_social_survey_step(id: int) -> void:
	if not _social_membership_free(id,false) or not _social_safe(id):
		return
	var phase: int=social.survey_phase(id)
	if phase==Social.SURVEY_WAIT:
		_npc_scouting[id]="social_observe"
		return
	var base:=_npc_forage_base(id)
	var returning:=phase==Social.SURVEY_RETURN
	var route: Dictionary=_maintenance.social_survey_route(base,id,social.survey_sector(id),returning,social.visit_base(id)!=0,social.visit_pixel(id))
	if route.get("status")=="walking" and registry.move_step(id,route["delta"]):
		_npc_scouting[id]="social_return" if returning else "social_survey"
		return
	if route.get("status")=="access":
		if returning:
			social.survey_finish(id)
		else:
			social.survey_wait(id)
		return
	# Blocked outward paths never force entry. Return or wait for a legal path.
	if not returning:
		social.survey_return(id)

func _npc_start_expedition(id: int) -> bool:
	if _maintenance==null or _npc_observer==null:
		return false
	var base:=_npc_forage_base(id)
	if base==0 or not _npc_expedition_reserve(id,true) or not _maintenance.start_expedition(base,id):
		return false
	return _npc_continue_expedition(id)

func _npc_continue_expedition(id: int) -> bool:
	if _maintenance==null or _npc_observer==null:
		return false
	var base:=_npc_forage_base(id)
	var phase: int=_maintenance.expedition_phase(base,id)
	if phase==Maintenance.EXP_IDLE:
		return false
	if phase==Maintenance.EXP_OUT:
		if not _npc_expedition_reserve(id,false):
			_maintenance.request_expedition_return(base,id)
		else:
			# Still uses real sensor, physical pickup and normal stock deposit.
			if _npc_seek_supply(id,false):
				_npc_scouting[id]="expedition"
				return true
			if _maintenance.supply_mark_count(base)==0:
				_maintenance.scout_observe(base,id)
	var route: Dictionary=_maintenance.expedition_route(base,id)
	if route.get("status")=="walking":
		if registry.move_step(id,route["delta"]):
			_npc_scouting[id]=route["mode"]
			return true
	elif route.get("status")=="home":
		return true
	# No valid route: hold/replan rather than drifting out of bounds or
	# teleporting. A failed outward step initiates a return attempt.
	_maintenance.request_expedition_return(base,id)
	_npc_scouting[id]="expedition_wait"
	return true
