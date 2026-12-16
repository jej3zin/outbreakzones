extends "res://world/world_scene.gd"
## Explicit opt-in preview. World geometry/player reused; Independent playable checkpoint profile.
const Registry = preload("res://outbreak/civilian_registry.gd")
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
var _display_counter: int = 0
var _attack_pending: bool = false
var _attack_directional: bool = false
var _attack_cursor := Vector2i.ZERO
var _player_dead: bool = false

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
	_refresh_preview()
	print("OZ_OUTBREAK_READY")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--oz-outbreak-save-fixture="):
			set_physics_process(false)
			_player.set_physics_process(false)
			call_deferred("_run_native_play_fixture", arg.trim_prefix("--oz-outbreak-save-fixture="))
			return
	if _benchmark:
		add_child(OutbreakProbe.new())

func _fail_preview() -> void:
	push_error("Outbreak preview initialization failed")
	set_physics_process(false)
	get_tree().quit(1)

func _physics_process(_delta: float) -> void:
	if _simulation.clock == null:
		return
	if _pending_save_action == "load":
		_pending_save_action = ""
		_attack_pending = false
		_handle_save_action("load")
		return
	if _player_dead:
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
	var after_sync: int = Time.get_ticks_usec() if measuring else 0
	if action == "save":
		_attack_pending = false
		_player.cancel_outbreak_dodge()
		_simulation.registry.sync_active(Terrain.chunk_at(_player.global_position))
		_handle_save_action("save")
		return
	if _attack_pending:
		_attack_pending = false
		_last_attack_result = _simulation.player_attack_result(_attack_cursor,_attack_directional,true)
		_show_attack_result(_last_attack_result)
	var before_sim: int = Time.get_ticks_usec() if measuring else 0
	if not _simulation.tick(Terrain.chunk_at(_player.global_position)):
		_fail_preview()
		return
	if _simulation.registry.entity(_simulation.registry.player_id())["state"] == Registry.State.DEAD:
		_finish_player_death()
		return
	var after_sim: int = Time.get_ticks_usec() if measuring else 0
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
	_status.text = _status.text.replace("World DEV", "Outbreak DEV")

func capture_play_state() -> Dictionary:
	if _simulation.clock == null or _attack_pending:
		return {}
	var camera = _player.get_node("FollowCamera")
	return Checkpoint.capture(_simulation.registry, _simulation.regions, _clock, _simulation.controller,
		{"id": _simulation.registry.player_id(), "position": _player.position, "zoom": camera.zoom_level()})

func restore_play_state(state: Dictionary) -> bool:
	if state.get("schema") != 3:
		return false
	var session := Checkpoint.restore(state)
	if session.is_empty():
		return false
	var replacement = Simulation.new()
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
	super.restore_state(world)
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
	if _benchmark:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if not _player_dead and not _simulation.clock.is_paused() and _pending_save_action.is_empty():
			if _player.request_outbreak_dodge():
				_save_notice.text = "Esquiva!"
			else:
				_save_notice.text = "Esquiva em recarga"
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _handle_save_action(action: String) -> void:
	if _benchmark:
		_save_notice.text = "Benchmark: saves desativados"
		return
	if action == "save":
		if _player_dead:
			_save_notice.text = "Partida encerrada | F9 carregar"
			return
		var state := capture_play_state()
		var result: Dictionary = _outbreak_store.save(state)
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
	_outbreak_label.text = "NPCs: %d | Ativos: %d | Grupos: %d\nRegião: %s | Afetados: %d | Infectados: %d | Mortos: %d" % [
		registry.count() - 1, registry.active_ids().size(), _simulation.groups().size(),
		["Civilização", "Infecção", "Colapso", "Sobrevivência", "Reconstrução"][regional["era"]],
		regional["affected"], regional["transformed"], regional["dead"]]
	var player: Dictionary = registry.entity(registry.player_id())
	_outbreak_label.text += "\nVida: %d/100 | Ataque: %d ticks | Esquiva: %d ticks" % [player["health"], player["cooldown"],_player.outbreak_dodge_remaining()]

func simulation() -> RefCounted:
	return _simulation

func marker_count() -> int:
	return _markers.size()

func _ready_marker() -> String:
	return "OZ_OUTBREAK_WORLD_BASE_READY"

func queue_player_attack_at(cursor: Vector2i, directional: bool = false) -> bool:
	if _benchmark or _simulation.clock == null or _player_dead or _attack_pending or _simulation.clock.is_paused():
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
	_player_dead = true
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
