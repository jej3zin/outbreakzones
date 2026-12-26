extends "res://world/world_scene.gd"
## Explicit opt-in preview. World geometry/player reused; Independent playable checkpoint profile.
const ShelterPolicy = preload("res://shelter/supply_policy.gd")
const ShelterPlacement = preload("res://shelter/placement.gd")
const ShelterProjection = preload("res://shelter/projection.gd")
const ShelterCheckpoint = preload("res://shelter/treatment_checkpoint.gd")
const CommunityCheckpoint = preload("res://shelter/community_checkpoint.gd")
const ShelterCodec = preload("res://shelter/scout_report_codec.gd")
const Party = preload("res://shelter/survivor_group.gd")
const GROUP_KEYS := [KEY_2,KEY_3,KEY_4,KEY_6,KEY_ESCAPE]
var _group_marks: Array[Line2D] = []
const TALK_KEYS := [KEY_TAB,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_ESCAPE]
var _escort: RefCounted
const ShelterStore = preload("res://shelter/treatment_store.gd")
const BaseRegistry = preload("res://shelter/base_registry.gd")
var _bases: RefCounted
var _maintenance: RefCounted
const BasePower = preload("res://shelter/base_power.gd")
var _power: RefCounted
const Foods = preload("res://survival/food_catalog.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const CropProjection = preload("res://shelter/agriculture_projection.gd")
const BaseAgriculture = preload("res://shelter/base_agriculture.gd")
var _agriculture: RefCounted
var _crop_projection: Node2D
var _crop_revision: int = -1
var _crop_floor: int = -1
const STOCK_ITEMS: Array[String] = ["wood","stone","scrap","food","water","bandage","cloth","seed","seed_carrot","seed_corn","food_fresh","food_carrot","food_corn","food_dried"]
const STOCK_LABELS: Array[String] = ["Madeira","Pedra","Sucata","Comida","Água","Bandagem","Tecido","Sementes","Sem. cenoura","Sem. milho","Vegetal","Cenoura","Milho","Comida seca"]
var _stock_index: int = 0
var _crop_index: int = 0
const EXPAND_BASE := KEY_B | KEY_MASK_SHIFT
var _territory := Rect2i()
var _aim := Vector3i.ZERO
var _aim_valid := false
const DEV_BASE_SIDE: int = 4
const ShelterFrameProbe = preload("res://performance/shelter_frame_probe.gd")
var _shelter_perf: bool = false
const ShelterCursor = preload("res://shelter/cursor.gd")
var _shelter: RefCounted
var _shelter_projection: Node2D
var _shelter_view: Dictionary = {}
var _shelter_floor: int = -1
var _shelter_revision: int = -1
var _shelter_cursor: Node2D
var _community_open := false
var _worker := 0
var _community_result: Label
var _selection: Line2D
var _result_until := 0
const COMMUNITY_KEYS := [KEY_F3,KEY_F4,KEY_F6,KEY_F7,KEY_F8,KEY_F10,KEY_F11,KEY_F12,KEY_BACKSPACE,KEY_DELETE]
const ORDER_TEXT := {
	"assigned":"atribuída","inactive":"região inativa","threat":"em fuga","access":"sem acesso",
	"capacity":"limite de cultivos","materials":"faltam insumos","planning":"buscando caminho",
	"walking":"a caminho","blocked":"rota bloqueada","outside":"fora da base","paused":"pausada",
	"done":"plantado","invalid":"invalidada","cancelled":"cancelada"
}
var _shelter_pending: Dictionary = {}
const Registry = preload("res://outbreak/civilian_registry.gd")
const SurvivalSession = preload("res://survival/session.gd")
const SurvivalCheckpoint = preload("res://survival/play_checkpoint.gd")
const SurvivalCodec = preload("res://survival/play_codec.gd")
const SurvivalNativeProbe = preload("res://survival/native_play_probe.gd")
const SurvivalSense = preload("res://outbreak/infected_perception.gd")
const LootVisual = preload("res://survival/loot_visual.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const OutbreakStore = preload("res://outbreak/checkpoint_store.gd")
const NpcVisual = preload("res://outbreak/npc_visual.gd")
const Population = preload("res://performance/outbreak_population.gd")
const OutbreakProbe = preload("res://performance/outbreak_frame_probe.gd")
const NativeProbe = preload("res://outbreak/native_play_probe.gd")
const CombatFeedback = preload("res://outbreak/combat_feedback.gd")
const PhaseProfile = preload("res://performance/outbreak_phase_profile.gd")
var _phase_profile: RefCounted
var _combat_feedback: Node2D
var _last_attack_result: Dictionary = {}
var _benchmark: bool = false
const PLAY_DIRECTORY: String = "user://outbreak-play/v1"
var _outbreak_store = OutbreakStore.new(PLAY_DIRECTORY)
var _simulation = Simulation.new()
var _markers: Dictionary = {}
var _outbreak_label: Label
const SettingsPolicy = preload("res://presentation/settings_policy.gd")
const JournalPanel = preload("res://presentation/journal_panel.gd")
var _journal_panel: CanvasLayer
const MapPanel = preload("res://presentation/map_panel.gd")
var _map_panel: CanvasLayer
const InventoryPanel = preload("res://presentation/inventory_panel.gd")
var _inventory_panel: CanvasLayer
const PauseMenu = preload("res://presentation/pause_menu.gd")
var _pause_menu: CanvasLayer
const IndustrialHUD = preload("res://presentation/industrial_hud.gd")
const SocialContextHUD = preload("res://presentation/social_context_hud.gd")
var _social_context: SocialContextHUD
var _industrial_hud: IndustrialHUD
var _hud_debug := false
var _hud_last_notice := ""
var _display_counter: int = 0
var _attack_pending: bool = false
var _attack_directional: bool = false
var _attack_cursor := Vector2i.ZERO
var _player_dead: bool = false
var _survival: RefCounted
var _survival_sleeping: bool = false
var _loot_markers: Dictionary = {}
const SURVIVAL_DIRECTORY: String = "user://survival-play/v1"

func _ready() -> void:
	super._ready()
	if Engine.physics_ticks_per_second != WorldClock.TICKS_PER_SECOND:
		return
	_benchmark = OS.get_cmdline_user_args().has("--oz-outbreak-perf")
	var registry = Registry.new()
	var regions = Regions.new()
	var ai = Controller.new()
	# Synthetic DEV policy, not approved balance.
	if not registry.configure([120, 120, 120, 120], 10000, 2701) or not registry.configure_combat(12, 20, 1 if _benchmark else 10, 6000 if _benchmark else 60) or not regions.configure(registry, 50, 40, 30, 80) or not ai.configure(registry, 120, 120, 12, 120):
		_fail_preview()
		return
	var player_id: int = registry.spawn_at(Vector2i(_player.position.round()), _floor)
	if not registry.bind_player(player_id):
		_fail_preview()
		return
	# Sample the physical body after its physics tick, never steer it as an NPC.
	_player.process_physics_priority = -1
	_player.enable_outbreak_dodge(not _benchmark)
	if _benchmark:
		if not Population.populate(registry, 256, true):
			_fail_preview()
			return
		# No player input in synthetic benchmark. Infected start east of player.
		_player.set_physics_process(false)
	else:
		for i in range(8):
			var id: int = registry.spawn_at(Vector2i(64 + i * 22, 32))
			if id == 0 or (i < 2 and not registry.expose(id)):
				_fail_preview()
				return
	registry.sync_active(Vector2i.ZERO)
	regions.refresh()
	if not _simulation.configure(_clock, registry, regions, ai):
		_fail_preview()
		return
	_outbreak_label = Label.new()
	_outbreak_label.name = "OutbreakStatus"
	_outbreak_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outbreak_label.position = Vector2(12, 85)
	get_node("HUD").add_child(_outbreak_label)
	_save_notice.text = "Mouse E/D: atacar | Espaço: esquiva | F5 salvar | F9 carregar"
	for label in [_status,_location,_save_notice]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_feedback = CombatFeedback.new()
	_combat_feedback.name = "CombatFeedback"
	add_child(_combat_feedback)
	var from_menu := get_tree().has_meta("oz_menu_request")
	if (from_menu or OS.get_cmdline_user_args().has("--oz-shelter")) and not _enable_shelter():
		_fail_preview()
		return
	if OS.get_cmdline_user_args().has("--oz-survival") and not _enable_survival():
		_fail_preview()
		return
	_enable_industrial_hud()
	if from_menu:
		var request: Dictionary = get_tree().get_meta("oz_menu_request")
		get_tree().remove_meta("oz_menu_request")
		if not request.is_empty():
			if not restore_play_state(request["state"]):
				get_tree().set_meta("oz_menu_error", "Save incompatível. Nenhum dado foi alterado.")
				get_tree().remove_meta("oz_menu_session")
				set_physics_process(false)
				get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
				return
			_save_notice.text = "Shelter carregado: geração %d" % request["generation"]
	_refresh_preview()
	print("OZ_OUTBREAK_READY")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--oz-outbreak-save-fixture="):
			set_physics_process(false)
			_player.set_physics_process(false)
			call_deferred("_run_native_play_fixture", arg.trim_prefix("--oz-outbreak-save-fixture="))
			return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--oz-survival-save-fixture="):
			set_physics_process(false)
			_player.set_physics_process(false)
			call_deferred("_run_survival_native_fixture",arg.trim_prefix("--oz-survival-save-fixture="))
			return
	if OS.get_cmdline_user_args().has("--oz-shelter-perf"):
		if _shelter == null or DisplayServer.get_name() == "headless":
			_fail_preview()
			return
		_shelter_perf = true
		if not ShelterFrameProbe.prepare(self):
			_fail_preview()
			return
		add_child(ShelterFrameProbe.new())
	elif _benchmark:
		add_child(OutbreakProbe.new())
	elif _shelter != null and (DisplayServer.get_name() != "headless" or OS.get_cmdline_user_args().has("--oz-pause-test")):
		SettingsPolicy.apply(get_tree(), SettingsPolicy.current(get_tree()), true, not from_menu, true)
		_pause_menu = PauseMenu.new()
		_pause_menu.name = "PauseMenu"
		add_child(_pause_menu)
		_inventory_panel = InventoryPanel.new()
		_inventory_panel.name = "InventoryPanel"
		add_child(_inventory_panel)
		_map_panel = MapPanel.new()
		_map_panel.name = "MapPanel"
		add_child(_map_panel)
		_journal_panel = JournalPanel.new()
		_journal_panel.name = "JournalPanel"
		add_child(_journal_panel)

func journal_can_open() -> bool:
	return inventory_can_open() and (_inventory_panel == null or not _inventory_panel.is_open()) and (_map_panel == null or not _map_panel.is_open())

func _journal_stamp() -> String:
	return Calendar.label_at(_clock.day_index())+" • "+_clock.time_text()

func journal_status_view() -> Dictionary:
	if _survival == null or _bases == null or _escort == null:
		return {}
	var base: Dictionary = _bases.base_view(_bases.active_id())
	return {"stamp":_journal_stamp(),"counts":inventory_pack_view().get("counts",{}),
		"base":bool(base.get("claimed",false)),"group":_escort.members.size(),
		"regions":_map_panel.visited_count() if _map_panel != null else 0}

func _journal_record(code: String) -> void:
	if _journal_panel != null:
		_journal_panel.record(code,_journal_stamp())

func map_can_open() -> bool:
	return inventory_can_open() and (_inventory_panel == null or not _inventory_panel.is_open())

func map_position_view() -> Dictionary:
	var actor: Dictionary = _simulation.registry.actor_view(_simulation.registry.player_id())
	if actor.is_empty():
		return {}
	var base_position: Variant = null
	if _bases != null:
		var base: Dictionary = _bases.base_view(_bases.active_id())
		if base.get("claimed",false):
			var bounds: Rect2i = base["bounds"]
			base_position = Vector2(bounds.position)*Terrain.TILE_SIZE+Vector2(bounds.size)*Terrain.TILE_SIZE/2
	return {"pixel":Vector2(actor["pixel"]),"floor":int(actor["floor"]),"base":base_position}

func inventory_can_open() -> bool:
	return _shelter != null and _survival != null and not _benchmark and not _shelter_perf and not _player_dead and not _survival_sleeping and not _clock.is_paused() and not _community_open and _escort != null and not _escort.panel and _escort.contact == 0 and _pending_save_action.is_empty() and _shelter_pending.is_empty() and not _attack_pending

func inventory_pack_view() -> Dictionary:
	return _survival.status_view().get("pack", {}) if _survival != null else {}

func inventory_use(id: String) -> bool:
	# Only the owning inventory overlay may issue this command; the established
	# session still validates needs, injuries, clock and conserved inventory debit.
	if _inventory_panel == null or not _inventory_panel.is_open() or not get_tree().paused or not inventory_can_open():
		return false
	if not Foods.RELIEF.has(id) and id not in ["water","bandage"]:
		return false
	var ok: bool = _survival.bandage() if id == "bandage" else _survival.consume(id)
	if ok:
		_journal_record("bandage" if id == "bandage" else ("drink" if id == "water" else "eat"))
	_player.set_survival_controls(_survival.can_sprint(),_survival_sleeping)
	_refresh_preview()
	return ok

func pause_menu_can_open() -> bool:
	# Existing context panels retain Esc to close; the next Esc pauses.
	return _shelter != null and not _benchmark and not _shelter_perf and (_inventory_panel == null or not _inventory_panel.is_open()) and (_map_panel == null or not _map_panel.is_open()) and (_journal_panel == null or not _journal_panel.is_open()) and (_escort == null or (not _escort.panel and _escort.contact == 0))

func pause_menu_can_save() -> bool:
	return get_tree().paused and not _player_dead and not _benchmark and not _shelter_perf and _pending_save_action.is_empty() and _shelter_pending.is_empty() and not _attack_pending

func pause_menu_can_load() -> bool:
	return get_tree().paused and not _benchmark and not _shelter_perf and _outbreak_store.load_latest().get("status") == "ok"

func pause_menu_checkpoint(action: String) -> String:
	if not get_tree().paused:
		return "A partida não está pausada."
	if action == "save" and not pause_menu_can_save():
		return "Salvar indisponível."
	if action == "load" and not pause_menu_can_load():
		return "Save indisponível."
	if action not in ["save", "load"]:
		return "Ação inválida."
	_handle_save_action(action)
	_refresh_preview()
	return _save_notice.text

func _fail_preview() -> void:
	push_error("Outbreak preview initialization failed")
	set_physics_process(false)
	get_tree().quit(1)

func _physics_process(_delta: float) -> void:
	if _simulation.clock == null:
		return
	if _pending_save_action == "load":
		_shelter_pending.clear()
		_pending_save_action = ""
		_attack_pending = false
		_handle_save_action("load")
		return
	if _player_dead:
		_shelter_pending.clear()
		_pending_save_action = ""
		return
	if _simulation.registry.entity(_simulation.registry.player_id())["state"] == Registry.State.DEAD:
		_finish_player_death()
		return
	var measuring := _phase_profile != null
	var started: int = Time.get_ticks_usec() if measuring else 0
	var action := _pending_save_action
	_pending_save_action = ""
	if action == "stairs":
		_player.cancel_outbreak_dodge()
		change_floor()
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	if not _simulation.registry.sync_player_position(Vector2i(_player.global_position.round()), _floor):
		_fail_preview()
		return
	if _map_panel != null:
		_map_panel.track(_player.global_position.round())
	if not _shelter_pending.is_empty():
		var command: Dictionary = _shelter_pending.duplicate()
		_shelter_pending.clear()
		if action.is_empty() and not _attack_pending:
			_shelter_command(command["key"],command["cell"])
	var after_sync: int = Time.get_ticks_usec() if measuring else 0
	if action == "save":
		_attack_pending = false
		_player.cancel_outbreak_dodge()
		_simulation.registry.sync_active(Terrain.chunk_at(_player.global_position))
		if _survival == null:
			_handle_save_action("save")
			return
		# Survival accounts for the physical tick before saving. Legacy behavior
		# remains unchanged; death on this tick cannot overwrite a live save.
	if _attack_pending:
		_attack_pending = false
		_last_attack_result = _simulation.player_attack_result(_attack_cursor,_attack_directional,true)
		_show_attack_result(_last_attack_result)
	var before_sim: int = Time.get_ticks_usec() if measuring else 0
	var center := Terrain.chunk_at(_player.global_position)
	var tick_ok: bool
	if _survival == null:
		tick_ok = _simulation.tick(center)
	else:
		var sheltered: bool = _floor == 1 or not _structures.interior_id().is_empty()
		var threatened: bool = _survival_threatened()
		if _survival_sleeping and not _survival.can_sleep(sheltered,threatened):
			_survival_sleeping = false
		var activity: int = SurvivalSession.Activity.SLEEP if _survival_sleeping else _player.survival_activity()
		if activity == SurvivalSession.Activity.SPRINT and not _survival.can_sprint():
			activity = SurvivalSession.Activity.WALK
		tick_ok = _simulation.tick_survival(center,_survival,activity,sheltered,_rain_preview and not sheltered,threatened)
		if tick_ok:
			if _survival_sleeping and not _survival.can_sleep(sheltered,_survival_threatened()):
				_survival_sleeping = false
			_player.set_survival_controls(_survival.can_sprint(),_survival_sleeping)
	if not tick_ok:
		_fail_preview()
		return
	if _simulation.registry.entity(_simulation.registry.player_id())["state"] == Registry.State.DEAD:
		_finish_player_death()
		return
	if _agriculture != null and _agriculture.has_community_board() and not _clock.is_paused():
		# Invalidate stale claims/targets before any save, even between movement ticks.
		_agriculture.planting_orders().advance(_clock.tick_of_day() % Simulation.AI_INTERVAL == 0)
	if _escort != null and not _clock.is_paused() and (_escort.worker != 0 or _escort.contact != 0):
		_escort.advance(_simulation.registry,_bases,_agriculture,_shelter,_simulation.npc_medical_actions() if _clock.tick_of_day()%Simulation.AI_INTERVAL == 0 else {})
		if _escort.contact != 0 and not _escort.in_reach(_simulation.registry,_escort.contact):
			_escort.contact = 0
			_save_notice.text = "Conversa encerrada • distância ou obstáculo"
	var after_sim: int = Time.get_ticks_usec() if measuring else 0
	if _shelter != null:
		_refresh_shelter_projection()
	if action == "save" and _survival != null:
		_handle_save_action("save")
	_refresh()
	var after_world: int = Time.get_ticks_usec() if measuring else 0
	# Presentation at 10 Hz; no second registry of actor state.
	_display_counter += 1
	var presented := _display_counter % Simulation.AI_INTERVAL == 0
	if presented:
		_refresh_preview()
	if measuring:
		var finished := Time.get_ticks_usec()
		var phase: int = _clock.tick_of_day()
		var category := "regional_ai" if phase % Simulation.REGION_INTERVAL == 0 else ("ai" if phase % Simulation.AI_INTERVAL == 0 else "ordinary")
		_phase_profile.record(category, presented, [after_sync-started, before_sim-after_sync, after_sim-before_sim, after_world-after_sim, finished-after_world, finished-started])

func begin_phase_profile() -> bool:
	if not _benchmark or _phase_profile != null or not OS.get_cmdline_user_args().has("--oz-outbreak-profile"):
		return false
	_phase_profile = PhaseProfile.new()
	return true

func phase_profile_report() -> Dictionary:
	return {} if _phase_profile == null else _phase_profile.report()

func _refresh() -> void:
	super._refresh()
	_status.text = _status.text.replace("World DEV", "Shelter DEV" if _shelter != null else "Outbreak DEV")
	if _escort != null:
		var header := _status.text.split("\n")
		header[0] = "Shelter DEV   •   E conversar   •   F2 grupo"
		if _escort.worker != 0:
			header[0] += "   •   %d/4" % _escort.members.size()
		_status.text = "\n".join(header)

func capture_play_state() -> Dictionary:
	if _shelter_perf or _simulation.clock == null or _attack_pending or not _shelter_pending.is_empty():
		return {}
	var camera = _player.get_node("FollowCamera")
	if _shelter != null:
		var checkpoint: Script = CommunityCheckpoint if _agriculture.has_community_board() else ShelterCheckpoint
		var snapshot: Dictionary = checkpoint.capture(_simulation,_survival,_shelter,_bases,_maintenance,_power,_agriculture,{"id":_simulation.registry.player_id(),"position":_player.position,"zoom":camera.zoom_level()})
		return ShelterCodec.wrap(snapshot,_escort,_simulation,_agriculture,_maintenance)
	var play: Dictionary = Checkpoint.capture(_simulation.registry, _simulation.regions, _clock, _simulation.controller,
		{"id": _simulation.registry.player_id(), "position": _player.position, "zoom": camera.zoom_level()})
	return play if _survival == null else SurvivalCheckpoint.capture(play,_survival)

func restore_play_state(state: Dictionary) -> bool:
	var session: Dictionary
	if _shelter != null:
		session = ShelterCodec.restore(state)
	elif _survival == null:
		if state.get("schema") != 3:
			return false
		session = Checkpoint.restore(state)
	else:
		session = SurvivalCheckpoint.restore(state)
	if session.is_empty():
		return false
	var replacement: RefCounted
	if _shelter != null:
		replacement = session["simulation"]
	else:
		replacement = Simulation.new()
		if not replacement.configure(session["clock"], session["registry"], session["regions"], session["controller"]):
			return false
	var view: Dictionary = session["player"]
	var actor: Dictionary = session["registry"].entity(view["id"])
	var world := {"seed": Terrain.SEED, "clock": session["clock"].snapshot(), "position": view["position"], "zoom": view["zoom"]}
	if actor["floor"] == 1:
		world["floor"] = 1
	# All data validated above before changing the live scene. Reuse World geometry restore only, not its storage.
	_clock = session["clock"]
	_simulation = replacement
	if _shelter != null:
		_escort = session.get("escort",Party.new())
		_simulation.escort = _escort
		_shelter = session["site"]
		_bases = session["bases"]
		_maintenance = session["maintenance"]
		_power = session["power"]
		_agriculture = session["agriculture"]
		_community_open = false
		_community_result.text = ""
		_worker = 0
		_crop_revision = -1
		_crop_floor = -1
		_stock_index = 0
		_crop_index = 0
		_shelter_floor = -1
		_shelter_revision = -1
		_shelter_pending.clear()
	if _survival != null:
		_survival = session["survival"]
		_survival_sleeping = false
		_player.set_survival_controls(_survival.can_sprint(),false)
	super.restore_state(world)
	if _map_panel != null:
		_map_panel.reset(Vector2(actor["pixel"]))
	if _journal_panel != null:
		_journal_panel.reset()
		_journal_record("load")
	if _shelter != null:
		_refresh_shelter_projection()
	_attack_pending = false
	_pending_save_action = ""
	_last_attack_result.clear()
	_combat_feedback.clear_feedback()
	_player.reset_outbreak_dodge()
	_player_dead = actor["state"] == Registry.State.DEAD
	_player.set_physics_process(not _player_dead)
	_display_counter = 0
	for marker in _markers.values():
		marker.reset_motion()
	_refresh_preview()
	if _player_dead:
		_finish_player_death()
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if _benchmark or _shelter_perf:
		return
	if _industrial_hud != null and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
		_hud_debug = not _hud_debug
		_refresh_preview()
		get_viewport().set_input_as_handled()
		return
	if _escort != null and event is InputEventKey and event.pressed and not event.echo and not _player_dead and not _survival_sleeping:
		var key: int = event.physical_keycode
		if key == KEY_F2 or (_escort.panel and key in GROUP_KEYS):
			if _shelter_pending.is_empty() and _pending_save_action.is_empty() and not _attack_pending:
				_shelter_pending = {"key":key,"cell":_player_base_cell()}
			get_viewport().set_input_as_handled()
			return
		if key in [KEY_F6,KEY_E]:
			_escort.panel = false
		if key == KEY_E and _escort.contact == 0:
			var building: Node2D = _structures.building_at(Terrain.chunk_at(_player.position))
			if building != null and building.at_stairs(_player.position):
				super._unhandled_key_input(event)
				return
		if key == KEY_E or (_escort.contact != 0 and key in TALK_KEYS):
			if _shelter_pending.is_empty() and _pending_save_action.is_empty() and not _attack_pending:
				_shelter_pending = {"key":key,"cell":_player_base_cell()}
			get_viewport().set_input_as_handled()
			return
		if _escort.panel and key in [KEY_1,KEY_5,KEY_7,KEY_8,KEY_9,KEY_0]:
			get_viewport().set_input_as_handled()
			return
		if _escort.contact != 0 and key == KEY_F6:
			_escort.contact = 0
	if _shelter != null and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F6 or (_community_open and event.physical_keycode in COMMUNITY_KEYS) or event.physical_keycode in [KEY_4,KEY_5,KEY_6,KEY_R,KEY_T,KEY_B,KEY_N,KEY_7,KEY_8,KEY_9,KEY_U,KEY_I,KEY_O,KEY_P,KEY_L,KEY_J,KEY_K,KEY_M,KEY_C,KEY_V,KEY_F,KEY_Y,KEY_Z,KEY_X,KEY_Q,KEY_0]):
		var pixel := get_global_mouse_position()
		var cell := Vector3i(floori(pixel.x/Terrain.TILE_SIZE),floori(pixel.y/Terrain.TILE_SIZE),_floor)
		if event.physical_keycode in [KEY_B,KEY_N,KEY_7,KEY_8,KEY_9,KEY_I,KEY_O,KEY_P,KEY_L,KEY_C,KEY_V,KEY_F,KEY_Y,KEY_Z,KEY_X,KEY_Q,KEY_0]:
			cell = _player_base_cell()
		if _shelter_pending.is_empty() and _pending_save_action.is_empty() and not _attack_pending:
			var expand: bool = _community_open and event.physical_keycode == KEY_B and event.shift_pressed
			_shelter_pending = {"key":EXPAND_BASE if expand else int(event.physical_keycode),"cell":cell}
		get_viewport().set_input_as_handled()
		return
	if _survival != null and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_G,KEY_1,KEY_2,KEY_3,KEY_H]:
		_survival_command(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if _survival_sleeping and event is InputEventKey and event.pressed and event.physical_keycode in [KEY_SPACE,KEY_E]:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if not _player_dead and not _simulation.clock.is_paused() and _pending_save_action.is_empty():
			if _player.request_outbreak_dodge():
				_save_notice.text = "Esquiva!"
			else:
				_save_notice.text = "Esquiva indisponível: resistência ou condição física" if _survival != null and not _survival.can_sprint() else "Esquiva em recarga"
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _handle_save_action(action: String) -> void:
	if _benchmark or _shelter_perf:
		_save_notice.text = "Benchmark: saves desativados"
		return
	if action == "save":
		if _player_dead:
			_save_notice.text = "Partida encerrada | F9 carregar"
			return
		var state := capture_play_state()
		var result: Dictionary = _outbreak_store.save(state)
		if result["status"] == "ok":
			_journal_record("save")
		_save_notice.text = "Outbreak salvo: geração %d" % result["generation"] if result["status"] == "ok" else "Save recusado: " + result["status"]
		if result.get("lock_retained", false):
			_save_notice.text += " | Bloqueio retido"
	elif action == "load":
		var result: Dictionary = _outbreak_store.load_latest()
		if result["status"] == "ok" and restore_play_state(result["state"]):
			_save_notice.text = ("Recuperado: geração " if result["recovered"] else "Outbreak carregado: geração ") + str(result["generation"])
		else:
			_save_notice.text = "Carga recusada: " + ("schema de partida inválido" if result["status"] == "ok" else result["status"])

func _refresh_preview() -> void:
	var context_view: Dictionary = {}
	var registry = _simulation.registry
	var visible_ids: Array[int] = []
	var center := Terrain.chunk_at(_player.global_position)
	for id in registry.active_ids():
		if id == registry.player_id():
			continue
		var actor: Dictionary = registry.entity(id)
		if actor["floor"] != _floor or (_floor == 1 and actor["chunk"] != center):
			continue
		visible_ids.append(int(id))
		if not _markers.has(id):
			var marker := NpcVisual.new()
			marker.name = "NPC_%d" % id
			get_node("Actors").add_child(marker)
			_markers[id] = marker
		var node: Node2D = _markers[id]
		node.apply_view(actor, _simulation.controller.decision(id), _clock.tick_of_day())
	for id in _markers.keys():
		if not visible_ids.has(id):
			var node: Node2D = _markers[id]
			node.get_parent().remove_child(node)
			node.queue_free()
			_markers.erase(id)
	var regional: Dictionary = _simulation.regions.region(center)
	_outbreak_label.text = "NPCs: %d | Ativos: %d | Grupos: %d%sRegião: %s | Afetados: %d | Infectados: %d | Mortos: %d" % [
		registry.count() - 1, registry.active_ids().size(), _simulation.groups().size()," | " if _shelter != null else "\n",
		["Civilização", "Infecção", "Colapso", "Sobrevivência", "Reconstrução"][regional["era"]],
		regional["affected"], regional["transformed"], regional["dead"]]
	var player: Dictionary = registry.entity(registry.player_id())
	_outbreak_label.text += "\nVida: %d/100 | Ataque: %d ticks | Esquiva: %d ticks" % [player["health"], player["cooldown"],_player.outbreak_dodge_remaining()]

	if _survival != null:
		_refresh_loot()
		var s: Dictionary = _survival.status_view()
		var n: Dictionary = s["needs"]
		var w: Dictionary = s["injuries"]
		var e: Dictionary = s["exposure"]
		var counts: Dictionary = s["pack"].get("counts",{})
		_outbreak_label.text += "\nFome %d%% | Sede %d%% | Energia %d%% | Resist. %d%%" % [int(n["hunger"]*100.0/108000),int(n["thirst"]*100.0/108000),int(n["energy"]*100.0/108000),int(n["stamina"]*100.0/108000)]
		_outbreak_label.text += "\nTemperatura %.1f C | Sanidade %d%% | Sangramento %d" % [e["body"]/1000.0,int(e["sanity"]*100.0/108000),w["bleeding"]]
		if _shelter != null:
			_outbreak_label.text += "\nComida %d | Veg. %d | Cen. %d | Milho %d | Seca %d | Água %d | Band. %d%s" % [counts.get("food",0),counts.get("food_fresh",0),counts.get("food_carrot",0),counts.get("food_corn",0),counts.get("food_dried",0),counts.get("water",0),counts.get("bandage",0)," | Sono" if _survival_sleeping else ""]
		else:
			_outbreak_label.text += "\nComida %d | Água %d | Bandagem %d | %s" % [counts.get("food",0),counts.get("water",0),counts.get("bandage",0),"Dormindo" if _survival_sleeping else "Acordado"]
		_outbreak_label.text += "\nG coletar | 1 comer | 2 beber | 3 bandagem | H dormir/acordar"
		if _shelter != null:
			_outbreak_label.text += "\nMadeira %d | Pedra %d | Sucata %d | Sementes G/C/M %d/%d/%d | Estruturas %d" % [counts.get("wood",0),counts.get("stone",0),counts.get("scrap",0),counts.get("seed",0),counts.get("seed_carrot",0),counts.get("seed_corn",0),_shelter_view.size()]
			_outbreak_label.text += "\nCursor: 4 barricada | 5 muro | 6 portão | R reparar | T portão | U reforçar"
			_outbreak_label.text += "\nBase %d | Local %s | B ocupar/criar | N abandonar | " % [_bases.active_id(),_base_location_text()]+_treatment_text()
			_outbreak_label.text += "\n"+_stock_text()+"\n"+_power_text()+"\n"+_crop_text()
			var talking: bool = _escort.contact != 0 and not _player_dead
			var panel: bool = (_community_open or talking or _escort.panel) and not _player_dead
			if (not _community_open or _player_dead) and _territory.has_area():
				_territory = Rect2i()
				queue_redraw()
			_refresh_territory(_community_open and panel)
			_status.visible = not panel
			var selected: int = _escort.contact if talking else (_worker if _community_open else 0)
			_show_group_marks(selected)
			_selection.visible = not _player_dead and _markers.has(selected)
			if _selection.visible:
				_selection.global_position = _markers[selected].global_position
			_community_result.visible = panel and _community_open and Time.get_ticks_msec() < _result_until and not _community_result.text.is_empty()
			if panel:
				if not _outbreak_label.has_theme_stylebox_override("normal"):
					_outbreak_label.add_theme_stylebox_override("normal",_community_result.get_theme_stylebox("normal"))
				_outbreak_label.position.y = 6
				if _escort.panel:
					_outbreak_label.text = _escort.summary(registry,_simulation.npc_defenses(),_simulation)
					if _social_context != null and not _hud_debug:
						context_view = _escort.presentation_view(registry,_simulation.npc_defenses(),_simulation)
				elif talking:
					_outbreak_label.text = _talk_text()
					if _social_context != null and not _hud_debug:
						context_view = _talk_projection()
				else:
					var projection := _community_projection()
					_outbreak_label.text = projection.legacy
					if _social_context != null and not _hud_debug:
						context_view = projection
			elif not _shelter_perf:
				if _outbreak_label.has_theme_stylebox_override("normal"):
					_outbreak_label.remove_theme_stylebox_override("normal")
					_outbreak_label.position.y = 85
				_outbreak_label.text = _outbreak_label.text.replace("NPCs:", "F6 Comunidade | NPCs:")
			_outbreak_label.reset_size()
		_present_industrial_hud(player,s,context_view)

func _enable_industrial_hud() -> void:
	if _survival == null or _benchmark:
		return
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" and "--oz-hud-test" not in args:
		return
	if "--oz-legacy-hud" in args or "--oz-shelter-perf" in args:
		return
	for arg in args:
		if arg.begins_with("--oz-survival-save-fixture=") or arg.begins_with("--oz-outbreak-save-fixture="):
			return
	_industrial_hud = IndustrialHUD.new()
	_industrial_hud.name = "IndustrialHUD"
	get_node("HUD").add_child(_industrial_hud)
	if _shelter != null:
		_social_context = SocialContextHUD.new()
		_social_context.name = "SocialContextHUD"
		get_node("HUD").add_child(_social_context)
	_hud_last_notice = _save_notice.text
	_industrial_hud.present_notice("Tab inventário • F3 diário • F4 mapa")
	# Normal interactive preview only; windowed CLI option and benchmarks retain their behavior.
	var engine_args := OS.get_cmdline_args()
	if DisplayServer.get_name() != "headless" and not get_tree().has_meta("oz_menu_session") and not ("--windowed" in engine_args or "-w" in engine_args):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func refresh_interface_settings() -> void:
	_refresh_preview()

func _present_industrial_hud(player: Dictionary, status: Dictionary, context_view: Dictionary = {}) -> void:
	if _industrial_hud == null:
		return
	var context_panel: bool = _escort != null and (_community_open or _escort.contact != 0 or _escort.panel) and not _player_dead
	var native_context := context_panel and not _hud_debug and _social_context != null and not context_view.is_empty()
	var legacy := _hud_debug or (context_panel and not native_context)
	if _social_context != null:
		_social_context.present(context_view if native_context else {})
	if native_context:
		_community_result.hide()
	_industrial_hud.visible = not context_panel and not legacy and SettingsPolicy.hud_enabled(get_tree())
	_status.visible = _hud_debug and not context_panel
	_location.visible = legacy
	_outbreak_label.visible = legacy
	_save_notice.visible = legacy
	if legacy or native_context:
		return
	var weather: int = Climate.Weather.RAIN if _rain_preview else int(_climate["weather"])
	var weather_text: String = Climate.weather_name(weather) + (" [DEV]" if _rain_preview else "")
	_industrial_hud.present(IndustrialHUD.compose(
		Calendar.label_at(_clock.day_index()), _clock.time_text(), weather_text,
		int(_climate["temperature_c"]), int(player["health"]), status,
		Foods.IDS if _shelter != null else [], _survival_sleeping, _player_dead))

func _enable_survival() -> bool:
	if _benchmark or _survival != null or _simulation.clock == null:
		return false
	_survival = SurvivalCheckpoint.build(_clock,_simulation.registry)
	if _survival == null:
		return false
	_outbreak_store = OutbreakStore.new(SURVIVAL_DIRECTORY,SurvivalCodec)
	_player.set_survival_controls(_survival.can_sprint(),false)
	_save_notice.text = "Survival DEV | G coletar | F5 salvar | F9 carregar"
	_refresh_loot()
	print("OZ_SURVIVAL_READY")
	return true

func _survival_threatened() -> bool:
	var registry = _simulation.registry
	var player: Dictionary = registry.actor_view(registry.player_id())
	if player.is_empty():
		return true
	# The physical sample can cross a chunk boundary before the scheduler.
	# Use its current authoritative chunk, not the previous tick's active set.
	if not registry.sync_active(player["chunk"]):
		return true
	for id in registry.active_ids():
		var other: Dictionary = registry.actor_view(id)
		if other["state"] == Registry.State.TRANSFORMED and registry.can_sense(player["pixel"],player["floor"],other["pixel"],other["floor"],80):
			return true
	return false

func _survival_command(key: int) -> bool:
	if _shelter_perf or _survival == null or _player_dead or _clock.is_paused() or not _pending_save_action.is_empty() or _attack_pending or not _shelter_pending.is_empty():
		return false
	var ok: bool = false
	if key == KEY_H:
		if _survival_sleeping:
			_survival_sleeping = false
			ok = true
		elif _survival.can_sleep(_floor == 1 or not _structures.interior_id().is_empty(),_survival_threatened()):
			_survival_sleeping = true
			ok = true
	elif not _survival_sleeping:
		if key == KEY_G:
			# Individual conserved transfers from nearby fixed DEV sources.
			for id in ([1,2,3,ShelterPolicy.SEED_SOURCE_ID,ShelterPolicy.VARIETY_SOURCE_ID] if _shelter != null else [1,2]):
				for item in SurvivalCheckpoint.ITEM_IDS:
					if _survival.take(id,item,1):
						ok = true
				if _shelter != null:
					for seed_id in Crops.SEED_IDS+Foods.IDS:
						if _survival.take(id,seed_id,1):
							ok = true
		elif key == KEY_1:
			ok = _survival.eat_next_food() if _shelter != null else _survival.consume("food")
		elif key == KEY_2:
			ok = _survival.consume("water")
		elif key == KEY_3:
			ok = _survival.bandage()
	if ok:
		var journal_actions := {KEY_G:"collect",KEY_1:"eat",KEY_2:"drink",KEY_3:"bandage",KEY_H:"sleep" if _survival_sleeping else "wake"}
		_journal_record(journal_actions[key])
	_player.set_survival_controls(_survival.can_sprint(),_survival_sleeping)
	_save_notice.text = "Survival: ação realizada" if ok else "Survival: ação indisponível"
	_refresh_preview()
	return ok

func simulation() -> RefCounted:
	return _simulation

func marker_count() -> int:
	return _markers.size()

func _ready_marker() -> String:
	return "OZ_OUTBREAK_WORLD_BASE_READY"

func queue_player_attack_at(cursor: Vector2i, directional: bool = false) -> bool:
	if _benchmark or _shelter_perf or not _shelter_pending.is_empty() or _survival_sleeping or _simulation.clock == null or _player_dead or _attack_pending or _simulation.clock.is_paused():
		return false
	if not Terrain.valid_chunk(Terrain.chunk_at(Vector2(cursor))):
		return false
	_attack_cursor = cursor
	_attack_directional = directional
	_attack_pending = true
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and event.pressed:
		queue_player_attack_at(Vector2i((get_canvas_transform().affine_inverse() * event.position).round()),event.button_index == MOUSE_BUTTON_RIGHT)
		get_viewport().set_input_as_handled()

func _finish_player_death() -> void:
	_shelter_pending.clear()
	_player_dead = true
	_survival_sleeping = false
	_attack_pending = false
	_pending_save_action = ""
	_combat_feedback.clear_feedback()
	_player.cancel_outbreak_dodge()
	_player.velocity = Vector2.ZERO
	_player.set_physics_process(false)
	_simulation.clock.set_paused(true)
	_refresh_preview()
	_save_notice.text = "Você morreu | F9 carregar ou reinicie"

func player_dead() -> bool:
	return _player_dead

func _run_native_play_fixture(mode: String) -> void:
	NativeProbe.run(self, mode)

func last_attack_result() -> Dictionary:
	return _last_attack_result.duplicate(true)

func _show_attack_result(result: Dictionary) -> void:
	match result["status"]:
		"hit":
			_save_notice.text = "Acerto! -%d HP | Infectado: %d/100" % [result["damage"],result["health"]]
		"out_of_range":
			_save_notice.text = "Fora de alcance: aproxime-se (%d/%d px)" % [ceili(result["distance"]),result["reach"]]
		"blocked":
			_save_notice.text = "Ataque bloqueado por obstáculo"
		"cooldown":
			_save_notice.text = "Aguarde o próximo ataque (%.1f s)" % (float(result["remaining"])/WorldClock.TICKS_PER_SECOND)
		"no_target":
			_save_notice.text = "Nenhum infectado no clique"
		_:
			_save_notice.text = "Ataque indisponível"
	if result.has("origin") and result.has("target"):
		_combat_feedback.show_attempt(result, _simulation.registry.player_combat_reach())
		_combat_feedback.animate_player(_player.get_node("Visual"),Vector2(result["target"])-Vector2(result["origin"]))

func _run_survival_native_fixture(mode: String) -> void:
	SurvivalNativeProbe.run(self,mode)

func _refresh_loot() -> void:
	if _survival == null:
		return
	var present: Array[int] = []
	for row in _survival.visual_sources(_floor):
		var id: int = row["id"]
		present.append(id)
		if not _loot_markers.has(id):
			var marker := LootVisual.new()
			marker.name = "SurvivalLoot_%d" % id
			get_node("Actors").add_child(marker)
			_loot_markers[id] = marker
		_loot_markers[id].apply_view(row)
	for id in _loot_markers.keys():
		if not present.has(id):
			var marker: Node2D = _loot_markers[id]
			marker.get_parent().remove_child(marker)
			marker.queue_free()
			_loot_markers.erase(id)

# H04c1 opt-in profile. All state is owned by the matching simulation.
func _enable_shelter() -> bool:
	if _benchmark or _survival != null or _simulation.clock == null:
		return false
	var site = ShelterPlacement.new()
	var bases = BaseRegistry.new()
	if not bases.configure(_simulation.registry):
		return false
	var survival: RefCounted = ShelterPolicy.build(_clock,_simulation.registry,ShelterPolicy.TREATMENT_VERSION)
	if survival == null or not site.configure(_simulation.registry) or not _simulation.attach_shelter(site):
		return false
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	if upkeep == null or not _simulation.attach_maintenance(upkeep,survival):
		return false
	var grid: RefCounted = survival.create_power(bases)
	if grid == null or not _simulation.attach_power(grid,survival):
		return false
	var farm: RefCounted = survival.create_agriculture(bases,site)
	if farm == null or not _simulation.attach_agriculture(farm,survival):
		return false
	_escort = Party.new()
	_simulation.escort = _escort
	_agriculture = farm
	_power = grid
	_maintenance = upkeep
	# Keep DEV status inside the 640x360 viewport above the location footer.
	_outbreak_label.add_theme_font_size_override("font_size",12)
	_outbreak_label.add_theme_constant_override("line_spacing",0)
	_community_result = Label.new()
	_community_result.name = "CommunityResult"
	_community_result.position = Vector2(12,258)
	_community_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_community_result.add_theme_font_size_override("font_size",14)
	_community_result.hide()
	get_node("HUD").add_child(_community_result)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("#0b1724ed")
	backing.set_content_margin_all(5.0)
	_community_result.add_theme_stylebox_override("normal",backing)
	_selection = Line2D.new()
	_selection.name = "SelectedCivilian"
	_selection.points = PackedVector2Array([Vector2(-12,-5),Vector2(0,2),Vector2(12,-5)])
	_selection.width = 3.0
	_selection.default_color = Color("#65fff0")
	_selection.z_index = 8
	_selection.hide()
	add_child(_selection)
	for i in range(Party.LIMIT):
		var mark := Line2D.new()
		mark.points = PackedVector2Array([Vector2(-8,1),Vector2(8,1)])
		mark.width = 2.0
		mark.z_index = 7
		mark.hide()
		add_child(mark)
		_group_marks.append(mark)
	_shelter = site
	_bases = bases
	_survival = survival
	_outbreak_store = OutbreakStore.new(ShelterStore.DIRECTORY,ShelterCodec)
	_crop_projection = CropProjection.new()
	_crop_projection.name = "ShelterCrops"
	_crop_projection.z_index = -1
	add_child(_crop_projection)
	_shelter_projection = ShelterProjection.new()
	_shelter_projection.name = "ShelterStructures"
	add_child(_shelter_projection)
	_shelter_projection.z_index = 0
	_shelter_cursor = ShelterCursor.new()
	_shelter_cursor.name = "ShelterCursor"
	_shelter_cursor.z_index = 5
	add_child(_shelter_cursor)
	_player.set_survival_controls(_survival.can_sprint(),false)
	_save_notice.text = "E conversar | F5 salvar | F6 comunidade | F9 carregar"
	_refresh_shelter_projection()
	_refresh_loot()
	print("OZ_SHELTER_READY")
	return true

func _refresh_shelter_projection() -> void:
	var crop_revision: int = _agriculture.revision()
	if crop_revision != _crop_revision or _crop_floor != _floor:
		var farm_state: Dictionary = _agriculture.snapshot()
		if farm_state.is_empty() or not _crop_projection.sync_view(farm_state["plots"],_floor):
			_fail_preview()
			return
		_crop_revision = crop_revision
		_crop_floor = _floor
	var revision: int = _shelter.geometry_revision()
	if revision == _shelter_revision and _shelter_floor == _floor:
		return
	var state: Dictionary = _shelter.projection_view()
	if not _shelter_projection.sync_view(state,_floor):
		_fail_preview()
		return
	_shelter_view = state
	_shelter_floor = _floor
	_shelter_revision = revision

func _shelter_command(key: int, cell: Vector3i) -> bool:
	if _shelter_perf or _shelter == null or _player_dead or _survival_sleeping or _clock.is_paused() or not _pending_save_action.is_empty() or _attack_pending or cell.z != _floor:
		return false
	if key == KEY_F2 or (_escort.panel and key in GROUP_KEYS):
		return _group_command(key)
	if key == KEY_E or (_escort.contact != 0 and key in TALK_KEYS):
		return _talk_command(key)
	var ok: bool = false
	match key:
		KEY_F3,KEY_F4,KEY_F6,KEY_F7,KEY_F8,KEY_F10,KEY_F11,KEY_F12,KEY_BACKSPACE,KEY_DELETE:
			var accepted := _community_command(key,cell)
			if key == KEY_F6:
				_community_result.text = ""
				_save_notice.text = "F5 salvar | F9 carregar | F6 comunidade"
			else:
				_report_community(key,accepted,cell)
			_refresh_preview()
			return accepted
		EXPAND_BASE: ok = _community_open and _bases.expand_community(_bases.base_at(_player_base_cell()))
		KEY_B,KEY_N: ok = _base_command(key)
		KEY_7,KEY_8,KEY_9,KEY_V: ok = _stock_command(key)
		KEY_I,KEY_O,KEY_P,KEY_L,KEY_F,KEY_Y: ok = _power_command(key)
		KEY_J,KEY_K,KEY_M,KEY_C,KEY_Z,KEY_X,KEY_Q,KEY_0: ok = _crop_command(key,cell)
		KEY_4: ok = _survival.build_shelter(_shelter,cell,"barricade")
		KEY_5: ok = _survival.build_shelter(_shelter,cell,"wall")
		KEY_6: ok = _survival.build_shelter(_shelter,cell,"gate")
		KEY_R: ok = _survival.repair_shelter(_shelter,cell)
		KEY_U: ok = _survival.reinforce_shelter(_shelter,_bases,cell)
		KEY_T:
			var row: Dictionary = _shelter.structure_view(cell)
			if row.get("kind") == "gate":
				ok = _survival.set_shelter_gate(_shelter,cell,not row["open"])
	if ok:
		var journal_actions := {KEY_B:"base",KEY_N:"abandon",EXPAND_BASE:"expand",KEY_4:"build",KEY_5:"build",KEY_6:"build",KEY_R:"repair",KEY_U:"reinforce",KEY_J:"plant",KEY_K:"water_crop",KEY_M:"harvest"}
		if journal_actions.has(key):
			_journal_record(journal_actions[key])
	_save_notice.text = "Shelter: ação realizada" if ok else "Shelter: ação indisponível (alcance, materiais ou ocupação)"
	if ok and key in [KEY_I,KEY_O,KEY_P,KEY_L,KEY_F,KEY_Y]:
		_save_notice.text = "Energia: mudança no próximo intervalo"
	if ok and key in [KEY_Z,KEY_X]:
		_save_notice.text = "Chuva: alteração para o próximo dia completo"
	if ok and key == KEY_Q:
		_save_notice.text = "Tratamento: estação instalada"
	if ok and key == KEY_0:
		var id: int = _bases.base_at(_player_base_cell())
		_save_notice.text = "Tratamento: lote iniciado (4h)" if _agriculture.treatment_status(id) == "tratando" else "Tratamento: água guardada no estoque"
	if ok and key in [KEY_J,KEY_K,KEY_M]:
		_save_notice.text = "Cultivo: "+("plantado" if key == KEY_J else "irrigado" if key == KEY_K else "colhido no estoque")
	_refresh_shelter_projection()
	if _community_open and key in [KEY_7,KEY_8,KEY_9,KEY_B,EXPAND_BASE]:
		_report_community(key,ok,cell)
		_save_notice.text = "F5 salvar | F9 carregar | F6 comunidade"
	_refresh_preview()
	return ok

# Cursor is presentation only; the queued command revalidates all authority.
func _process(_delta: float) -> void:
	if _industrial_hud != null and _save_notice.text != _hud_last_notice:
		_hud_last_notice = _save_notice.text
		_industrial_hud.present_notice(_hud_last_notice, _player_dead)
	if _shelter_cursor == null:
		return
	var pixel := get_global_mouse_position()
	var cell := Vector3i(floori(pixel.x/Terrain.TILE_SIZE),floori(pixel.y/Terrain.TILE_SIZE),_floor)
	var active: bool = not _player_dead and not _survival_sleeping and not _clock.is_paused() and _floor == 0
	var row: Dictionary = _shelter.structure_view(cell)
	_shelter_cursor.show_cell(cell,row,active)

# Base commands run after the physical sample is synchronized, not from a
# remote cursor. Only traditional 4x4 bases snap to the grid.
func _player_base_cell() -> Vector3i:
	var actor: Dictionary = _simulation.registry.actor_view(_simulation.registry.player_id())
	var pixel: Vector2i = actor["pixel"]
	return Vector3i(floori(float(pixel.x)/Terrain.TILE_SIZE),floori(float(pixel.y)/Terrain.TILE_SIZE),actor["floor"])

func _base_location_text() -> String:
	var id: int = _bases.base_at(_player_base_cell())
	if id == 0:
		return "fora"
	return "%d (%s)" % [id,"ocupada" if _bases.base_view(id)["claimed"] else "abandonada"]

func _base_command(key: int) -> bool:
	var cell := _player_base_cell()
	if cell.z != 0 or _bases == null:
		return false
	var id: int = _bases.base_at(cell)
	if key == KEY_N:
		if id == 0 or not _bases.abandon(id):
			return false
		_agriculture.clear_auto_base(id)
		_maintenance.clear_worker_repair(id)
		_maintenance.clear_supply_base(id)
		_maintenance.clear_scout_base(id)
		return true
	if key != KEY_B:
		return false
	if id != 0:
		return _bases.occupy(id)
	if _community_open:
		return _bases.create_base(BaseRegistry.centered(Vector2i(cell.x,cell.y),Vector2i(8,4))) != 0
	var origin := Vector2i(floori(float(cell.x)/DEV_BASE_SIDE)*DEV_BASE_SIDE,floori(float(cell.y)/DEV_BASE_SIDE)*DEV_BASE_SIDE)
	return _bases.create_base(Rect2i(origin,Vector2i.ONE*DEV_BASE_SIDE)) != 0

# Selection is presentation only. Actual transfers revalidate local territory,
# living owner, calendar and the exact authoritative pack at execution time.
func _stock_command(key: int) -> bool:
	if key == KEY_7:
		_stock_index = (_stock_index+1)%STOCK_ITEMS.size()
		return true
	if key not in [KEY_8,KEY_9,KEY_V]:
		return false
	var id: int = _bases.base_at(_player_base_cell())
	if key == KEY_V:
		return id != 0 and _survival.preserve_food(id,STOCK_ITEMS[_stock_index])
	return id != 0 and _survival.transfer_base_stock(id,STOCK_ITEMS[_stock_index],1,key == KEY_8)

func _stock_text() -> String:
	var id: int = _bases.base_at(_player_base_cell())
	var stock: Dictionary = _maintenance.stock_view(id)
	var counts: Dictionary = stock.get("counts",{})
	var quantity: String = str(counts.get(STOCK_ITEMS[_stock_index],0)) if id != 0 else "-"
	var item: String = STOCK_ITEMS[_stock_index]
	var validity: String = ""
	if item in Foods.IDS:
		var stock_days: int = Foods.remaining_hours(stock.get("freshness",{}),item)
		var pack: Dictionary = _survival.status_view()["pack"]
		var pack_days: int = Foods.remaining_hours(pack.get("freshness",{}),item)
		validity = " (%dh base/%dh inv.)" % [stock_days,pack_days]
	return "Estoque: %s %s%s | 7 sel. 8 guardar 9 retirar | V secar 2+1 mad." % [STOCK_LABELS[_stock_index],quantity,validity]

# Commands only act on the base under the authoritative player sample.
func _power_command(key: int) -> bool:
	var id: int = _bases.base_at(_player_base_cell())
	if id == 0:
		return false
	match key:
		KEY_I: return _survival.install_base_power(id,BasePower.Device.SOLAR)
		KEY_O: return _survival.install_base_power(id,BasePower.Device.BATTERY)
		KEY_P: return _survival.install_base_power(id,BasePower.Device.LAMP)
		KEY_F: return _survival.install_base_power(id,BasePower.Device.FRIDGE)
		KEY_Y: return _survival.set_base_fridge(id,not _power.grid_view(id).get("cold_requested",false))
		KEY_L:
			var grid: Dictionary = _power.grid_view(id)
			return _survival.set_base_lamp(id,not grid.get("requested",false))
	return false

func _power_text() -> String:
	var id: int = _bases.base_at(_player_base_cell())
	var grid: Dictionary = _power.grid_view(id)
	if grid.is_empty():
		return "Energia: fora da base | I solar O bat P lâmp L liga F frio Y liga"
	var installed: int = grid["installed"]
	var active: int = grid["active"]
	var flags: Array[String] = []
	for device in [BasePower.Device.SOLAR,BasePower.Device.BATTERY,BasePower.Device.LAMP,BasePower.Device.FRIDGE]:
		flags.append("+" if (active & device) != 0 else "~" if (installed & device) != 0 else "-")
	# Last interval is historical, not a real-time visual lighting claim.
	return "I solar%s O bat%s(%d/24) P lâmp%s L:%s F frio%s Y:%s | últ. +%d L:%s F:%s" % [flags[0],flags[1],grid["charge"],flags[2],"on" if grid["requested"] else "off",flags[3],"on" if grid["cold_requested"] else "off",grid["generated"],"sim" if grid["served"] else "não","sim" if grid["cold_served"] else "não"]

# Cursor cell is sampled at keypress; local ownership and reach revalidated
# when the queued command runs after the physical player sample.
func _crop_command(key: int, cell: Vector3i) -> bool:
	if key == KEY_C:
		_crop_index = (_crop_index+1)%Crops.SEED_IDS.size()
		return true
	var id: int = _bases.base_at(_player_base_cell())
	if id == 0:
		return false
	match key:
		KEY_J: return _survival.plant_crop(id,cell,Crops.SEED_IDS[_crop_index])
		KEY_K: return _survival.water_crop(id,cell)
		KEY_M: return _survival.harvest_crop(id,cell)
		KEY_Z: return _survival.install_rain_collector(id)
		KEY_X: return _survival.set_auto_irrigation(id,not _agriculture.collector_view(id).get("requested",false))
		KEY_Q: return _survival.install_water_treatment(id)
		KEY_0: return _survival.operate_water_treatment(id)
	return false

func _crop_text() -> String:
	var pixel := get_global_mouse_position()
	var cell := Vector3i(floori(pixel.x/Terrain.TILE_SIZE),floori(pixel.y/Terrain.TILE_SIZE),_floor)
	var row: Dictionary = _agriculture.plot_view(cell)
	var selected: String = Crops.definition(Crops.SEED_IDS[_crop_index])["label"]
	var status: String = "1 sem. + 1 água"
	if not row.is_empty():
		var crop: Dictionary = Crops.definition(row["seed_id"])
		status = "%s %d/%d U%d/4 S%d" % [crop["label"],row["growth"],crop["maturity"],row["moisture"],row["dry_days"]]
	var collector: Dictionary = _agriculture.collector_view(_bases.base_at(_player_base_cell()))
	var water: String = "Z capt. X auto -"
	if not collector.is_empty():
		water = "Z chuva %d/12 X:%s%s" % [collector["reserve"],"on" if collector["requested"] else "off","~" if collector["requested"] != collector["enabled"] else ""]
	return "C %s | J plantar | K regar | M colher | " % selected+status+" | "+water

func _treatment_text() -> String:
	var id: int = _bases.base_at(_player_base_cell())
	return "Q trat. 0 operar: %s" % _agriculture.treatment_status(id)

func _community_command(key: int, cell: Vector3i) -> bool:
	if key == KEY_F6:
		_community_open = not _community_open
		return true
	var base: int = _bases.base_at(_player_base_cell())
	if not _community_open or not _bases.can_access_stock(base):
		return false
	var board: RefCounted = _agriculture.planting_orders() if _agriculture.has_community_board() else null
	if key == KEY_F4:
		return _maintenance.toggle_autonomy(base)
	if key == KEY_F3:
		return _maintenance.toggle_supply(base,STOCK_ITEMS[_stock_index])
	if key == KEY_F12:
		return _maintenance.toggle_worker_repair(base)
	if key == KEY_F11:
		var ok: bool = _agriculture.toggle_auto_cell(base,cell,Crops.SEED_IDS[_crop_index])
		if ok:
			queue_redraw()
		return ok
	if key == KEY_F7:
		var candidates: Array[int] = []
		if board != null:
			for member in board.members_at(base):
				candidates.append(member)
		for id in _simulation.registry.active_ids():
			if _bases.worker_inside(base,id) and (board == null or board.member_base(id) == 0):
				candidates.append(id)
		# Prefer a local member after loading. For a new group, pick the nearest
		# eligible civil first and retain stable ID cycling on later presses.
		if _escort.worker in candidates and _worker not in candidates:
			_worker = _escort.worker
		elif not candidates.is_empty() and _worker not in candidates and (board == null or board.member_base(candidates[0]) == 0):
			var player_pixel: Vector2i = _simulation.registry.actor_view(1)["pixel"]
			var best := INF
			for id in candidates:
				var distance := player_pixel.distance_squared_to(_simulation.registry.actor_view(id)["pixel"])
				if distance < best:
					best = distance
					_worker = id
		else:
			_worker = 0 if candidates.is_empty() else candidates[(candidates.find(_worker)+1)%candidates.size()]
		return _worker != 0
	if _worker == 0:
		return false
	if key == KEY_F8:
		if not _bases.worker_inside(base,_worker) or _worker not in _simulation.registry.active_ids():
			return false
		var orders: RefCounted=_agriculture.planting_orders()
		var first: bool=orders.members_at(base).is_empty()
		if not orders.enroll(base,_worker):
			return false
		if first:
			_maintenance.initialize_autonomy(base)
		return true
	if board == null or board.member_base(_worker) != base:
		return false
	match key:
		KEY_DELETE:
			if not board.leave(_worker):
				return false
			if _maintenance.expedition_view(base).get("worker")==_worker:
				_maintenance._finish_expedition(base)
			return true
		KEY_BACKSPACE: return board.cancel(board.latest(_worker).get("id",0))
		KEY_F10:
			var traveling: bool=_maintenance.expedition_phase(base,_worker)!=_maintenance.EXP_IDLE
			if traveling and not _bases.worker_inside(base,_worker):
				_maintenance.request_expedition_return(base,_worker)
				return false
			var accepted: bool=not board.assign(board.next_id(),base,_worker,cell,Crops.SEED_IDS[_crop_index]).is_empty()
			if traveling and accepted:
				_maintenance._finish_expedition(base)
			return accepted
	return false

func _report_community(key: int, ok: bool, cell: Vector3i) -> void:
	var base: int = _bases.base_at(_player_base_cell())
	var civil := "Civil #%d" % _worker
	var item := STOCK_LABELS[_stock_index]
	var message := ""
	if ok:
		match key:
			EXPAND_BASE: message = "Base #%d ampliada para 16×16." % base
			KEY_B: message = "Base #%d ativa. F7 seleciona um civil." % base
			KEY_F7: message = civil + " selecionado."
			KEY_F8: message = civil + " vinculado à base #%d. Autonomia: %s" % [base,_maintenance.autonomy_status(base)]
			KEY_F4: message = "Autonomia comunitária: "+_maintenance.autonomy_status(base)
			KEY_F3: message = "Coleta externa de %s: %s." % [item,"autorizada" if _maintenance.supply_enabled(base,STOCK_ITEMS[_stock_index]) else "desativada"]
			KEY_F12: message = "Reparos autônomos: %s." % ("autorizados" if _maintenance.worker_repair_enabled(base) else "desativados")
			KEY_F11: message = "Cultivo automático %s em (%d, %d)." % ["removido" if _agriculture.auto_cell_view(cell).is_empty() else "autorizado",cell.x,cell.y]
			KEY_F10: message = "Ordem #%d criada para %s em (%d, %d)." % [_agriculture.planting_orders().latest(_worker)["id"],civil,cell.x,cell.y]
			KEY_BACKSPACE: message = "Ordem cancelada para " + civil + "."
			KEY_DELETE: message = civil + " desvinculado."
			KEY_7: message = "Item selecionado · " + item
			KEY_8: message = "Depósito confirmado · +1 " + item
			KEY_9: message = "Retirada confirmada · -1 " + item
	elif key == EXPAND_BASE and _bases.can_access_stock(base):
		var size: Vector2i = _bases.base_view(base)["bounds"].size
		message = "Base já está no tamanho máximo." if size == Vector2i(16,16) else "Expansão bloqueada por outra base ou limite do mapa."
	elif key == KEY_B:
		message = "Base indisponível. Tente outro bloco livre."
	elif not _bases.can_access_stock(base):
		message = "Entre em uma base sua ou use B para criar uma."
	elif key in [KEY_8,KEY_9]:
		var source: Dictionary = _survival.status_view()["pack"]["counts"] if key == KEY_8 else _maintenance.stock_view(base)["counts"]
		if source.get(STOCK_ITEMS[_stock_index],0) == 0:
			message = item + (" em falta na mochila. Use G para coletar." if key == KEY_8 else " em falta na base.")
		else:
			message = "Transferência recusada. Confira espaço e acesso."
	elif key == KEY_F4:
		message = "Autonomia indisponível nesta base."
	elif key == KEY_F3:
		message = "Coleta recusada: escolha um item não perecível."
	elif key == KEY_F11:
		message = "Cultivo automático recusado: solo, limite ou território."
	elif key == KEY_F7:
		message = "Nenhum civil disponível nesta base. Aguarde e use F7."
	elif _worker == 0:
		message = "Use F7 para selecionar um civil primeiro."
	else:
		var board: RefCounted = _agriculture.planting_orders() if _agriculture.has_community_board() else null
		var member: int = board.member_base(_worker) if board != null else 0
		if key == KEY_F8 and member != 0:
			message = civil + " já vinculado à base #%d." % member
		elif key != KEY_F8 and member != base:
			message = "Use F8 para vincular o civil nesta base."
		elif key == KEY_BACKSPACE:
			message = "Nenhuma ordem ativa para cancelar."
		elif key==KEY_F10 and _maintenance.expedition_phase(base,_worker)!=_maintenance.EXP_IDLE and not _bases.worker_inside(base,_worker):
			message = "Retorno solicitado. Aguarde antes de atribuir ordem."
		elif board != null and board.busy(_worker):
			message = "Ordem ativa. Aguarde ou cancele com Backspace."
		elif not _bases.worker_inside(base,_worker) or _worker not in _simulation.registry.active_ids():
			message = "Escolha com F7 um civil em rotina dentro da base."
		elif not _agriculture._worker_target(base,cell):
			message = "Alvo inválido. Mire solo livre cultivável nesta base."
		else:
			message = "Ordem recusada. Confira reservas e limite de ordens."
	_community_result.text = OS.get_keycode_string(key) + ("   OK   " if ok else "   RECUSADO   ") + message
	_community_result.modulate = Color("#85ffe2") if ok else Color("#ffca83")
	_result_until = Time.get_ticks_msec()+5000
	_community_result.reset_size()
	print("OZ_COMMUNITY ",_community_result.text)

# Presentation only. Use the actual saved perimeter, including old 4x4 claims.
func _draw() -> void:
	if not _territory.has_area():
		return
	var area := Rect2(Vector2(_territory.position)*Terrain.TILE_SIZE,Vector2(_territory.size)*Terrain.TILE_SIZE)
	draw_rect(area,Color("#43deb51a"))
	draw_rect(area,Color("#55efcf"),false,2.0)
	for row in _agriculture.auto_checkpoint():
		var cell: Vector3i = row["cell"]
		if _territory.has_point(Vector2i(cell.x,cell.y)):
			var tile := Rect2(Vector2(cell.x,cell.y)*Terrain.TILE_SIZE,Vector2.ONE*Terrain.TILE_SIZE)
			draw_rect(tile.grow(-5),Color("#e3c15b"),false,2.0)
	var aim := Rect2(Vector2(_aim.x,_aim.y)*Terrain.TILE_SIZE,Vector2.ONE*Terrain.TILE_SIZE)
	draw_rect(aim.grow(-3),Color("#71ff8d") if _aim_valid else Color("#ff8169"),false,2.0)

func _refresh_territory(panel: bool) -> void:
	if not panel:
		return
	var base: int = _bases.base_at(_player_base_cell())
	if not _bases.can_access_stock(base):
		base = _bases.active_id() if _floor == 0 else 0
	var bounds: Rect2i = _bases.base_view(base).get("bounds",Rect2i())
	var cursor := (get_global_mouse_position()/Terrain.TILE_SIZE).floor()
	var target := Vector3i(int(cursor.x),int(cursor.y),_floor)
	var valid: bool = _bases.can_access_stock(base) and _agriculture._worker_target(base,target)
	if bounds != _territory or target != _aim or valid != _aim_valid:
		_territory = bounds
		_aim = target
		_aim_valid = valid
		queue_redraw()

func _community_text() -> String:
	return _community_projection().legacy

func _community_projection() -> Dictionary:
	var base: int = _bases.base_at(_player_base_cell())
	var here := _player_base_cell()
	var lines := PackedStringArray(["COMUNIDADE    F6 fechar    F7 selecionar    F8 vincular    Del desvincular"])
	var left: Array = []
	var right: Array = []
	var notice := _community_result.text if Time.get_ticks_msec() < _result_until else ""
	var notice_color: Color = _community_result.modulate
	lines.append("Vida %d   Posição (%d, %d)   7 escolher   8 depositar   9 retirar" % [_simulation.registry.entity(1)["health"],here.x,here.y])
	var pack: Dictionary = _survival.status_view()["pack"]["counts"]
	var item := STOCK_ITEMS[_stock_index]
	var selected := "%s (%s)   |   Mochila %d" % [STOCK_LABELS[_stock_index],item,pack.get(item,0)]
	if not _bases.can_access_stock(base):
		lines.append(selected)
		lines.append("B criar 8×4 centrada aqui • Shift+B ampliar depois")
		var preview := BaseRegistry.centered(Vector2i(here.x,here.y),Vector2i(16,16))
		lines.append("Previsão 16×16   X %d a %d   Y %d a %d" % [preview.position.x,preview.end.x-1,preview.position.y,preview.end.y-1])
		left.append({"title":"TERRITÓRIO","rows":["Vida %d • posição (%d, %d)" % [_simulation.registry.entity(1)["health"],here.x,here.y],"Sem acesso a uma base.",lines[3],lines[4]]})
		left.append({"title":"CARGA SELECIONADA","rows":[selected,"7 escolher • 8 depositar • 9 retirar"]})
		right.append({"title":"MEMBROS","rows":["Entre em uma base própria ou pressione B para criar.","F7 selecionar • F8 vincular","Del desvincular"]})
		return {"mode":"community","legacy":"\n".join(lines),"left":left,"right":right,"notice":notice,"notice_color":notice_color}
	var stock: Dictionary = _maintenance.stock_view(base)["counts"]
	lines.append(selected + "   |   Base #%d • %d" % [base,stock.get(item,0)])
	left.append({"title":"ESTOQUE • BASE #%d" % base,"rows":[STOCK_LABELS[_stock_index],"Mochila %d   |   Base %d" % [pack.get(item,0),stock.get(item,0)],"7 escolher • 8 depositar • 9 retirar"]})
	lines.append("F4 %s | F12 reparos %s | F3 coleta %s | Cargas %d" % [_maintenance.autonomy_status(base),"ON" if _maintenance.worker_repair_enabled(base) else "OFF","ON" if _maintenance.supply_enabled(base,item) else "OFF",_maintenance.supply_in_transit(base)])
	left.append({"title":"AUTONOMIA","rows":["F4 "+_maintenance.autonomy_status(base),"F12 reparos: "+("ON" if _maintenance.worker_repair_enabled(base) else "OFF"),"F3 coleta: "+("ON" if _maintenance.supply_enabled(base,item) else "OFF"),"Cargas em trânsito: %d" % _maintenance.supply_in_transit(base)]})
	var bounds: Rect2i = _bases.base_view(base)["bounds"]
	var hint := "Shift+B ampliar para 16×16" if bounds.size != Vector2i(16,16) else "Área máxima"
	lines.append("%d×%d   X %d a %d   Y %d a %d   |   %s" % [bounds.size.x,bounds.size.y,bounds.position.x,bounds.end.x-1,bounds.position.y,bounds.end.y-1,hint])
	var territory_rows := ["Vida %d • posição (%d, %d)" % [_simulation.registry.entity(1)["health"],here.x,here.y],lines[-1]]
	if bounds.size != Vector2i(16,16):
		var future := BaseRegistry.expansion(bounds)
		lines.append("Após expansão   X %d a %d   Y %d a %d" % [future.position.x,future.end.x-1,future.position.y,future.end.y-1])
		territory_rows.append(lines[-1])
	left.push_front({"title":"TERRITÓRIO","rows":territory_rows})
	var seed: String = Crops.SEED_IDS[_crop_index]
	var cursor := (get_global_mouse_position()/Terrain.TILE_SIZE).floor()
	var valid: bool = _agriculture._worker_target(base,Vector3i(int(cursor.x),int(cursor.y),_floor))
	var reason := "solo livre" if valid else "solo inválido ou ocupado"
	if not bounds.has_point(Vector2i(cursor)):
		reason = "fora da base"
	lines.append("C trocar   Custo 1 semente (%s) + 1 água   |   Estoque %d / %d" % [Crops.definition(seed)["label"],stock.get(seed,0),stock.get("water",0)])
	var authorized: Dictionary = _agriculture.auto_cell_view(Vector3i(int(cursor.x),int(cursor.y),_floor))
	lines.append("F10 plantar (%d, %d) • %s | Backspace cancelar" % [cursor.x,cursor.y,reason])
	lines.append("F11 cultivo automático: %s | %d/%d células" % ["marcado" if not authorized.is_empty() else "livre",_agriculture.auto_cell_count(base),_agriculture.MAX_PER_BASE])
	right.append({"title":"CULTIVO","rows":[lines[-3],lines[-2],lines[-1]]})
	var worker_rows: Array = []
	var board: RefCounted = _agriculture.planting_orders() if _agriculture.has_community_board() else null
	var bound: bool = board != null and board.member_base(_worker) == base
	if _worker == 0:
		lines.append("F7 para selecionar um civil nesta base.")
	else:
		var state := "VINCULADO" if bound else "SEM VÍNCULO LOCAL"
		var actor: Dictionary = _simulation.registry.actor_view(_worker)
		if not actor.is_empty():
			worker_rows.append("Vida %d/100" % actor["health"])
			var pos := (Vector2(actor["pixel"])/Terrain.TILE_SIZE).floor()
			state += "   (%d, %d)" % [pos.x,pos.y]
			if actor["floor"] != 0 or not bounds.has_point(Vector2i(pos)):
				state += "   FORA DA BASE"
		var injury: Dictionary = _simulation.npc_injury_view(_worker)
		if injury.get("bleeding",0)>0:
			state += " | Sang. %d"%injury["bleeding"]
		var action: Dictionary = _simulation.npc_farm_actions().get(_worker,{})
		if not action.is_empty():
			state += " | "+["Colheu","Regou","Plantou"][action["kind"]]
		var memory: Dictionary=_maintenance.scout_memory_summary(_worker)
		if memory["visited"]>0 or memory["sources"]>0 or memory["danger"]>0:
			state += " | Visit. %d Fontes %d Riscos %d"%[memory["visited"],memory["sources"],memory["danger"]]
		var reports: Dictionary=_maintenance.scout_report_summary(_worker)
		if reports["sources"]>0 or reports["danger"]>0:
			state += " | Relatos F%d R%d"%[reports["sources"],reports["danger"]]
		var scouting: String=_simulation.npc_scouting(_worker)
		if scouting=="scout" or scouting=="observe":
			state += " | Explorando"
		elif scouting=="return":
			state += " | Retornando"
		var mission: int=_maintenance.expedition_phase(base,_worker)
		if mission==_maintenance.EXP_OUT:
			state += " | Expedição"
		elif mission==_maintenance.EXP_RETURN:
			state += " | Retorno da expedição"
		var cargo: Dictionary = _maintenance.supply_cargo(_worker)
		if not cargo.is_empty():
			state += " | Carga: "+STOCK_LABELS[STOCK_ITEMS.find(cargo["item"])]
		lines.append("Civil #%d   •   %s" % [_worker,state])
	worker_rows.append(lines[-1])
	if bound:
		var row: Dictionary = board.latest(_worker)
		if not row.is_empty():
			lines.append("Ordem #%d   %s (%d, %d)   •   %s" % [row["id"],Crops.definition(row["seed"])["label"],row["cell"].x,row["cell"].y,ORDER_TEXT[row["state"]]])
			worker_rows.append(lines[-1])
	right.append({"title":"CIVIL SELECIONADO","rows":worker_rows})
	return {"mode":"community","legacy":"\n".join(lines),"left":left,"right":right,"notice":notice,"notice_color":notice_color}

func _talk_projection() -> Dictionary:
	var id: int = _escort.contact
	var actor: Dictionary = _simulation.registry.actor_view(id)
	if actor.is_empty():
		return {}
	var enrolled: bool = _escort.members.has(id)
	var bleeding: int = _simulation.npc_injury_view(id).get("bleeding",0)
	return {"mode":"talk","id":id,"health":actor["health"],"care":"Sangramento %d"%bleeding if bleeding>0 else "",
		"status":_escort.members[id].status if enrolled else "Ainda não acompanha você",
		"actions":["2  Siga-me","3  Aguarde aqui","4  Volte à base","5  Dispensar"] if enrolled else ["1  Convidar para acompanhar"],
		"notice":_escort.notice}

func _talk_command(key: int) -> bool:
	var ok := true
	if key == KEY_ESCAPE or (key == KEY_E and _escort.contact != 0):
		_escort.contact = 0
		_escort.notice = "E conversar • F6 comunidade"
	elif key == KEY_E or key == KEY_TAB:
		ok = _escort.open(_simulation.registry,key == KEY_TAB)
		if ok:
			_community_open = false
	else:
		ok = _escort.command(key,_simulation.registry,_bases,_agriculture)
		if ok and key in [KEY_1,KEY_5]:
			_journal_record("recruit" if key == KEY_1 else "dismiss")
	_save_notice.text = _escort.notice
	print("OZ_C02 ",OS.get_keycode_string(key)," ",_escort.contact," ", "OK " if ok else "RECUSADO ",_escort.notice)
	_refresh_preview()
	return ok

func _talk_text() -> String:
	var lines := PackedStringArray(["CONVERSA   •   Civil #%d     Tab trocar     E fechar" % _escort.contact])
	if _escort.members.has(_escort.contact):
		lines.append("2 Siga-me     3 Aguarde aqui     4 Volte à base     5 Dispensar")
		lines.append("Estado • "+_escort.members[_escort.contact].status)
	else:
		lines.append("1 Convidar para acompanhar")
		if _escort.worker != 0:
			lines.append("Grupo • %d/%d   F2 ordens coletivas" % [_escort.members.size(),Party.LIMIT])
	lines.append(_escort.notice)
	return "\n".join(lines)

func _group_command(key: int) -> bool:
	var ok := true
	if key in [KEY_F2,KEY_ESCAPE]:
		_escort.panel = key == KEY_F2 and not _escort.panel
		_community_open = false
		_escort.contact = 0
		_escort.replies.clear()
		_escort.notice = "Ordens para membros visíveis a até 7 células." if _escort.panel else "E conversar • F2 grupo"
	else:
		ok = _escort.collective(key,_simulation.registry,_bases,_agriculture)
	_save_notice.text = _escort.notice
	print("OZ_C02B ",OS.get_keycode_string(key)," ",_escort.notice," ",_escort.replies)
	_refresh_preview()
	return ok

func _show_group_marks(selected: int) -> void:
	var index := 0
	for id in _escort.members:
		if id == selected or not _markers.has(id) or _player_dead:
			continue
		var mark := _group_marks[index]
		mark.global_position = _markers[id].global_position
		mark.default_color = Color("#ffbd59") if _simulation.registry.actor_view(id)["health"] <= Party.VULNERABLE else Color("#73e5ff")
		mark.show()
		index += 1
	while index < _group_marks.size():
		_group_marks[index].hide()
		index += 1
