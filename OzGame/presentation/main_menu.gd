extends Control
## Native menu for the existing Shelter DEV profile. No save writes.
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
const WALLPAPER = preload("res://art/menu/norberg_dusk.webp")
const CharacterPanel = preload("res://presentation/character_setup.gd")
const WorldPanel = preload("res://presentation/world_setup.gd")
const ModePanel = preload("res://presentation/new_game_mode.gd")
const GAME = "res://outbreak/outbreak.tscn"
const ACTIONS = ["CONTINUAR", "NOVO JOGO", "CARREGAR JOGO", "CONFIGURAÇÕES", "SAIR"]
var _buttons: Array[Button] = []
var _previous: Dictionary = {}
var _save: Dictionary = {}
var _notice: Label
var _dialog: ConfirmationDialog
const SettingsPanel = preload("res://presentation/settings_panel.gd")
const SettingsPolicy = preload("res://presentation/settings_policy.gd")
var _settings: Control
var _font: SystemFont
var _mode_panel: Control
var _world_panel: Control
var _character_panel: Control
var _selected_mode: StringName = &""
var _background: TextureRect

func _ready() -> void:
	var window := get_window()
	_previous = {"size": window.content_scale_size, "mode": window.content_scale_mode,
		"aspect": window.content_scale_aspect, "stretch": window.content_scale_stretch}
	window.content_scale_size = Vector2i(1672, 941)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	SettingsPolicy.apply(get_tree(), SettingsPolicy.current(get_tree()), false, not get_tree().has_meta("oz_menu_session"), true)
	var background := TextureRect.new()
	_background = background
	background.texture = WALLPAPER
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["DejaVu Sans Condensed", "Liberation Sans Narrow", "Noto Sans"])
	_font.font_weight = 800
	_font.font_stretch = 85
	for i in ACTIONS.size():
		var button := Button.new()
		button.name = ["Continue", "NewGame", "LoadGame", "Settings", "Quit"][i]
		button.text = ACTIONS[i]
		button.position = Vector2(36, 383 + i * 80)
		button.size = Vector2(365, 72)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", _font)
		button.add_theme_font_size_override("font_size", 32)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, _style(state))
		button.add_theme_color_override("font_color", Color("#f0dfb9"))
		button.add_theme_color_override("font_disabled_color", Color("#82796b"))
		button.add_theme_color_override("font_focus_color", Color("#fff0d1"))
		button.pressed.connect(_action.bind(i))
		add_child(button)
		_buttons.append(button)
	_notice = Label.new()
	_notice.position = Vector2(48, 795)
	_notice.size = Vector2(360, 105)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_color_override("font_color", Color("#f0dfb9"))
	_notice.add_theme_font_size_override("font_size", 19)
	add_child(_notice)
	_dialog = ConfirmationDialog.new()
	_dialog.title = "Outbreak Zones"
	_dialog.ok_button_text = "Confirmar"
	_dialog.cancel_button_text = "Voltar"
	add_child(_dialog)
	_settings = SettingsPanel.new()
	_settings.name = "SettingsPanel"
	add_child(_settings)
	_settings.visibility_changed.connect(_settings_visibility)
	_mode_panel = ModePanel.new()
	_mode_panel.name = "NewGameMode"
	add_child(_mode_panel)
	_mode_panel.hide()
	_mode_panel.back_requested.connect(_close_modes)
	_mode_panel.advance_requested.connect(_advance_mode)
	_world_panel = WorldPanel.new()
	_world_panel.name = "WorldSetup"
	add_child(_world_panel)
	_world_panel.hide()
	_world_panel.back_requested.connect(_return_to_modes)
	_world_panel.advance_requested.connect(_advance_world)
	_character_panel = CharacterPanel.new()
	_character_panel.name = "CharacterSetup"
	add_child(_character_panel)
	_character_panel.hide()
	_character_panel.back_requested.connect(_return_to_world)
	_character_panel.start_requested.connect(_start_character)
	_refresh_save()
	_buttons[1].grab_focus()
	if get_tree().has_meta("oz_menu_error"):
		_notice.text = str(get_tree().get_meta("oz_menu_error"))
		get_tree().remove_meta("oz_menu_error")
	print("OZ_MAIN_MENU_READY")

func _style(state: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.content_margin_left = 37
	style.content_margin_right = 12
	if state in ["hover", "pressed", "focus"]:
		style.bg_color = Color("#641817ed") if state != "pressed" else Color("#8b211b")
		style.border_color = Color("#a69774")
		style.set_border_width_all(3)
		style.set_corner_radius_all(8)
	return style

func _refresh_save() -> void:
	_save = Store.new(ShelterStore.DIRECTORY, Codec).load_latest()
	var valid: bool = _save.get("status") == "ok"
	_buttons[0].disabled = not valid
	_buttons[2].disabled = not valid
	_notice.text = "" if valid or _save.get("status") == "missing" else "Save indisponível: " + str(_save.get("status"))

func _action(index: int) -> void:
	if _settings.visible:
		return
	match index:
		0:
			_start(true)
		1:
			_open_modes()
		2:
			_refresh_save()
			if _save.get("status") == "ok":
				_confirm("Carregar a geração %d do Shelter DEV?" % _save["generation"], _start.bind(true))
		3:
			_settings.open(false)
		4:
			get_tree().quit()

func _open_modes() -> void:
	_background.hide()
	_notice.hide()
	for button in _buttons:
		button.hide()
	_mode_panel.open()

func _close_modes() -> void:
	_character_panel.hide()
	_selected_mode = &""
	_world_panel.hide()
	_mode_panel.hide()
	_background.show()
	_notice.show()
	for button in _buttons:
		button.show()
	_refresh_save()
	_buttons[1].grab_focus()

func _advance_mode(mode: StringName) -> void:
	if not _mode_panel.visible or not ModePanel.is_playable(mode):
		return
	_selected_mode = mode
	_mode_panel.hide()
	_world_panel.open()

func _return_to_modes() -> void:
	_selected_mode = &""
	_world_panel.hide()
	_mode_panel.open()

func _advance_world(config: Dictionary) -> void:
	if not _world_panel.visible or config.is_empty() or config != _world_panel.draft():
		return
	if not ModePanel.allows_character_creation(_selected_mode):
		return
	_world_panel.hide()
	_character_panel.open(_selected_mode)

func _return_to_world() -> void:
	_character_panel.hide()
	_world_panel.open()

func _start_character(config: Dictionary) -> void:
	if not _character_panel.visible or not ModePanel.allows_character_creation(_selected_mode):
		return
	if config.is_empty() or config != _character_panel.draft() or _world_panel.draft().is_empty():
		return
	_refresh_save()
	var warning := "As configurações de mundo e personagem são uma prévia e ainda não alteram o jogo. Testar Shelter DEV com o mundo e personagem fixos atuais?"
	if _save.get("status") == "ok":
		warning += "\nOs saves existentes não serão apagados. F5 gravará nova geração no perfil atual."
	_confirm(warning, _start.bind(false))

func _confirm(message: String, callback: Callable) -> void:
	for connection in _dialog.confirmed.get_connections():
		_dialog.confirmed.disconnect(connection["callable"])
	_dialog.dialog_text = message
	_dialog.confirmed.connect(callback, CONNECT_ONE_SHOT)
	_dialog.popup_centered(Vector2i(530, 180))

func _settings_visibility() -> void:
	for button in _buttons:
		button.focus_mode = Control.FOCUS_NONE if _settings.visible else Control.FOCUS_ALL
	if not _settings.visible:
		_buttons[3].grab_focus()

func _start(load_save: bool) -> void:
	if load_save:
		_refresh_save()
		if _save.get("status") != "ok":
			_notice.text = "Não foi possível carregar o save."
			return
	get_tree().set_meta("oz_menu_session", true)
	get_tree().set_meta("oz_menu_request", _save if load_save else {})
	_restore_scaling()
	var error := get_tree().change_scene_to_file(GAME)
	if error != OK:
		_close_modes()
		get_tree().remove_meta("oz_menu_request")
		get_tree().remove_meta("oz_menu_session")
		_notice.text = "Não foi possível iniciar o jogo."

func _restore_scaling() -> void:
	var window := get_window()
	window.content_scale_size = _previous["size"]
	window.content_scale_mode = _previous["mode"]
	window.content_scale_aspect = _previous["aspect"]
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if SettingsPolicy.current(get_tree()).integer_scale else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
