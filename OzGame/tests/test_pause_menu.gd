extends SceneTree
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
const GAME := "res://outbreak/outbreak.tscn"
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: ", message)
	else:
		failed += 1
		push_error(message)

func _escape(panel: CanvasLayer) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	panel._input(event)

func _run() -> void:
	var store := Store.new(ShelterStore.DIRECTORY, Codec)
	if store.load_latest()["status"] != "missing":
		push_error("Pause test requires empty isolated profile")
		quit(1)
		return
	change_scene_to_file(GAME)
	await scene_changed
	var game = current_scene
	var panel = game._pause_menu
	_check(panel != null and not paused and not panel._overlay.visible, "Shelter interactive pause available")
	if panel == null:
		quit(1)
		return
	game._escort.panel = true
	_check(not panel.open() and not paused, "Escape retains group context")
	game._escort.panel = false
	game._escort.contact = 2
	_check(not panel.open() and not paused, "Escape retains conversation context")
	game._escort.contact = 0
	_escape(panel)
	_check(paused and panel._overlay.visible and panel._buttons[0].has_focus(), "Escape opens pause and focuses resume")
	_check(not panel._buttons[1].disabled and panel._buttons[2].disabled, "save enabled, absent load disabled")
	var frozen: Dictionary = game.capture_play_state()
	var pos: Vector2 = game._player.position
	var tick: int = game._clock.tick_of_day()
	_check(not frozen.is_empty(), "complete authoritative snapshot captures paused session")
	Input.action_press("move_right")
	for j in range(10):
		await physics_frame
	Input.action_release("move_right")
	_check(game._clock.tick_of_day() == tick and game._player.position == pos, "world clock and player do not move while paused")
	_check(game.capture_play_state() == frozen, "all checkpointed simulation state unchanged across pause")
	game._pending_save_action = "save"
	panel._refresh_actions()
	_check(panel._buttons[1].disabled and game.pause_menu_checkpoint("save") == "Salvar indisponível.", "queued actions guard pause save")
	game._pending_save_action = ""
	panel._refresh_actions()
	panel._action(1)
	var saved := store.load_latest()
	_check(saved.get("status") == "ok" and saved.get("generation") == 1 and saved.get("state") == frozen, "pause Save writes exact existing checkpoint")
	if saved.get("status") != "ok":
		quit(1)
		return
	_check(paused and not panel._buttons[2].disabled, "Save keeps simulation paused and enables Load")
	panel._action(3)
	_check(panel._settings.visible and paused, "settings opens without unpausing")
	panel._settings.hide()
	_escape(panel)
	_check(not paused and not panel._overlay.visible, "Escape resumes")
	for j in range(10):
		await physics_frame
	_check(game._clock.tick_of_day() > tick, "normal time advances after resume")
	_escape(panel)
	var later: Dictionary = game.capture_play_state()
	panel._action(2)
	_check(paused and panel._confirm.visible and game.capture_play_state() == later, "Load waits for confirmation")
	panel._confirm.hide()
	_check(game.capture_play_state() == later, "cancel Load does not alter progress")
	panel._action(2)
	panel._confirm.confirmed.emit()
	_check(paused and game._clock.tick_of_day() == tick and store.load_latest() == saved, "confirmed Load restores saved clock without writing")
	panel._confirm.hide()
	panel._action(4)
	_check(panel._confirm.visible and current_scene == game and paused, "Main Menu warns before leaving")
	panel._confirm.hide()
	_check(current_scene == game and paused, "cancel Main Menu stays paused")
	panel._action(4)
	panel._confirm.confirmed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == "res://scenes/main_menu.tscn" and not paused, "confirmed Main Menu returns and releases pause")
	_check(store.load_latest() == saved, "return does not overwrite save")
	print("OZ_PAUSE_MENU: %d/%d PASS" % [passed, passed + failed])
	quit(0 if failed == 0 else 1)
