extends SceneTree
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
const WorldPanel = preload("res://presentation/world_setup.gd")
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
	var world = menu._world_panel
	_check(world.visible and not mode.visible, "Sandbox advances to world setup")
	_check(world._difficulty.item_count == 5 and WorldPanel.DIFFICULTIES == ["Fácil", "Normal", "Difícil", "Pesadelo", "Letal"] and world.draft()["difficulty"] == "Normal", "five approved difficulties with Normal default")
	_check(world.draft()["spread"] == "regional_patient_zero", "regional propagation contract")
	_check(WorldPanel.valid_seed("") and WorldPanel.valid_seed("0") and WorldPanel.valid_seed("2147483647") and not WorldPanel.valid_seed("2147483648") and not WorldPanel.valid_seed("-1") and not WorldPanel.valid_seed("abc"), "bounded seed validation")
	world._seed.text = "abc"
	world._validate()
	_check(world._advance.disabled and world.draft().is_empty(), "invalid seed prevents advance")
	world._random_seed()
	_check(WorldPanel.valid_seed(world._seed.text) and not world._seed.text.is_empty() and not world._advance.disabled, "random seed is valid")
	world._name_field.text = "   "
	world._validate()
	_check(world._advance.disabled, "blank name prevents advance")
	world._name_field.text = "Teste OZ"
	world._validate()
	_check(WorldPanel.calendar_index(1, 4, 28) == 111 and WorldPanel.calendar_index(1, 0, 0) == 364 and WorldPanel.calendar_index(2, 1, 1) == 365 and WorldPanel.calendar_index(1, 1, 29) == -1, "fictional calendar including neutral day")
	world._month.select(3)
	world._day.value = 17
	world._confirm_calendar()
	world._difficulty.select(4)
	_check(world.draft()["difficulty"] == "Letal" and world.draft()["start"] == "calendar" and world.draft()["day_index"] == 100, "custom date and difficulty captured in draft")
	world._back.pressed.emit()
	_check(mode.visible and not world.visible, "world setup Back returns to mode selection")
	mode._advance.pressed.emit()
	_check(world.draft()["name"] == "Teste OZ" and world.draft()["difficulty"] == "Letal", "draft survives Back and Forward")
	world._advance.pressed.emit()
	_check(menu._dialog.visible and menu._dialog.dialog_text.contains("ainda não alteram"), "explicit preview disclaimer before fixed Shelter")
	_check(not has_meta("oz_menu_request") and store.load_latest()["status"] == "missing", "draft does not affect game or save")
	menu._dialog.confirmed.emit()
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
	menu._world_panel._advance.pressed.emit()
	_check(menu._dialog.visible and menu._dialog.dialog_text.contains("não serão apagados"), "new game with existing save requires confirmation")
	menu._dialog.hide()
	_check(menu._world_panel.visible and store.load_latest() == saved, "cancel leaves world setup and save unchanged")
	menu._world_panel._back.pressed.emit()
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
