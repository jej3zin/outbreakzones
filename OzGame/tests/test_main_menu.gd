extends SceneTree
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
const ModePanel = preload("res://presentation/new_game_mode.gd")
const MENU = "res://scenes/main_menu.tscn"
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

func _run() -> void:
	# Must only run in an empty, explicitly isolated XDG profile.
	var store := Store.new(ShelterStore.DIRECTORY, Codec)
	if store.load_latest()["status"] != "missing":
		push_error("Main menu test requires a fresh save profile")
		quit(1)
		return
	var scale := root.content_scale_size
	change_scene_to_file(MENU)
	await scene_changed
	var menu = current_scene
	_check(menu._buttons.size() == 5, "five native buttons")
	_check(menu._buttons[0].disabled and menu._buttons[2].disabled, "missing save disables load")
	_check(menu._buttons[1].has_focus(), "new game initially focused")
	_check(root.content_scale_size == Vector2i(1672, 941), "menu high-resolution canvas")
	menu._action(3)
	_check(menu._settings.visible, "settings opens")
	menu._settings.hide()
	menu._action(1)
	var mode = menu._mode_panel
	_check(mode.visible and not menu._buttons[1].visible, "new game displays mode selection")
	_check(mode._history.disabled and not mode._sandbox.disabled, "Story disabled and Sandbox available")
	_check(mode._sandbox.has_focus(), "Sandbox initially focused")
	_check(ModePanel.STORY_PROTAGONIST == "Kohn Norberg", "Story uses Kohn Norberg")
	_check(not ModePanel.allows_character_creation(ModePanel.STORY) and ModePanel.allows_character_creation(ModePanel.SANDBOX) and not ModePanel.allows_character_creation(&"other"), "character creation only in Sandbox")
	_check(not ModePanel.is_playable(ModePanel.STORY) and not ModePanel.is_playable(&"other"), "Story and unknown modes cannot launch")
	menu._advance_mode(ModePanel.STORY)
	_check(current_scene == menu and not has_meta("oz_menu_request"), "Story cannot bypass disabled choice")
	mode._back.pressed.emit()
	_check(not mode.visible and menu._buttons[1].visible and menu._buttons[1].has_focus(), "Back restores main menu and focus")
	menu._action(1)
	mode._advance.pressed.emit()
	await scene_changed
	var game = current_scene
	_check(game._shelter != null, "new game enters Shelter")
	_check(root.content_scale_size == scale, "game scaling restored")
	_check(not has_meta("oz_menu_request"), "menu request consumed")
	_check(store.load_latest()["status"] == "missing", "new game does not write a save")
	game._handle_save_action("save")
	var saved := store.load_latest()
	_check(saved.get("status") == "ok" and saved.get("generation") == 1, "existing F5 store writes generation")
	if saved.get("status") != "ok":
		quit(1)
		return
	change_scene_to_file(MENU)
	await scene_changed
	menu = current_scene
	_check(not menu._buttons[0].disabled and not menu._buttons[2].disabled, "valid save enables both actions")
	menu._action(1)
	menu._mode_panel._advance.pressed.emit()
	_check(menu._dialog.visible, "new game with existing save requires confirmation")
	menu._dialog.hide()
	_check(menu._mode_panel.visible and store.load_latest() == saved, "cancel leaves mode and save unchanged")
	menu._mode_panel._back.pressed.emit()
	menu._action(2)
	_check(menu._dialog.visible and menu._dialog.dialog_text.contains("1"), "load shows real save generation")
	menu._dialog.confirmed.emit()
	await scene_changed
	game = current_scene
	_check(game._shelter != null and game._save_notice.text.contains("geração 1"), "load restores saved Shelter")
	_check(store.load_latest() == saved, "loading leaves save unchanged")
	change_scene_to_file(MENU)
	await scene_changed
	current_scene._action(0)
	await scene_changed
	_check(current_scene._save_notice.text.contains("geração 1"), "continue restores same generation")
	_check(store.load_latest() == saved, "continue leaves save unchanged")
	print("OZ_MAIN_MENU: %d/%d PASS" % [passed, passed + failed])
	quit(0 if failed == 0 else 1)
