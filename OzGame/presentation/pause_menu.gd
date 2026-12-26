extends CanvasLayer
## Pause overlay only; the simulation tree stays paused during all menu actions.
const ACTIONS := ["CONTINUAR", "SALVAR JOGO", "CARREGAR JOGO", "CONFIGURAÇÕES", "MENU PRINCIPAL"]
var _game: Node
var _overlay: Control
var _buttons: Array[Button] = []
var _notice: Label
var _confirm: ConfirmationDialog
var _settings: AcceptDialog
var _fullscreen: CheckButton
var _owns_pause := false
var _font: SystemFont

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent()
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["DejaVu Sans Condensed", "Liberation Sans Narrow", "Noto Sans"])
	_font.font_weight = 700
	_font.font_stretch = 90
	_overlay = Control.new()
	_overlay.name = "PauseOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.53)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var panel := Panel.new()
	panel.name = "IndustrialPanel"
	var shell := _style(false, false)
	shell.bg_color = Color("#1b1b1a")
	shell.border_color = Color("#ad9366")
	shell.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", shell)
	_overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -82
	panel.offset_top = -116
	panel.offset_right = 82
	panel.offset_bottom = 116
	_label(panel, "☣", Rect2(5, 5, 154, 25), 23, Color("#e93328"))
	_label(panel, "PAUSADO", Rect2(5, 30, 154, 25), 20, Color("#f0dfb9"))
	var line := ColorRect.new()
	line.color = Color("#a69774")
	line.position = Vector2(28, 57)
	line.size = Vector2(108, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)
	for i in ACTIONS.size():
		var button := Button.new()
		button.name = ["Resume", "Save", "Load", "Settings", "MainMenu"][i]
		button.text = ACTIONS[i]
		button.position = Vector2(8, 64 + i * 25)
		button.size = Vector2(148, 24)
		button.add_theme_font_override("font", _font)
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", Color("#f0dfb9"))
		button.add_theme_color_override("font_focus_color", Color("#fff1cf"))
		button.add_theme_color_override("font_hover_color", Color("#fff1cf"))
		button.add_theme_color_override("font_disabled_color", Color("#82796b"))
		button.add_theme_stylebox_override("normal", _style(false, false))
		button.add_theme_stylebox_override("disabled", _style(false, false))
		button.add_theme_stylebox_override("hover", _style(true, false))
		button.add_theme_stylebox_override("pressed", _style(true, false))
		button.add_theme_stylebox_override("focus", _style(true, true))
		button.pressed.connect(_action.bind(i))
		panel.add_child(button)
		_buttons.append(button)
	_notice = _label(panel, "Esc • Voltar ao jogo", Rect2(6, 192, 152, 36), 10, Color("#e5d2ae"))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Outbreak Zones"
	_confirm.ok_button_text = "Confirmar"
	_confirm.cancel_button_text = "Voltar"
	_confirm.exclusive = true
	add_child(_confirm)
	_settings = AcceptDialog.new()
	_settings.title = "Configurações"
	_settings.ok_button_text = "Voltar"
	_settings.exclusive = true
	add_child(_settings)
	_fullscreen = CheckButton.new()
	_fullscreen.text = "Tela cheia (sessão atual)"
	_fullscreen.toggled.connect(_set_fullscreen)
	_settings.add_child(_fullscreen)
	_overlay.hide()

func _label(parent: Control, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _style(selected: bool, focus: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#641817") if selected else Color.TRANSPARENT
	box.border_color = Color("#c4a777")
	box.set_border_width_all(1 if selected else 0)
	box.set_corner_radius_all(2)
	if focus:
		box.border_color = Color("#eed1a0")
	return box

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE):
		return
	if _confirm.visible or _settings.visible:
		return
	if _owns_pause:
		get_viewport().set_input_as_handled()
		close()
	elif open():
		get_viewport().set_input_as_handled()

func open() -> bool:
	if _owns_pause or get_tree().paused or not _game.pause_menu_can_open():
		return false
	_owns_pause = true
	get_tree().paused = true
	_overlay.show()
	_notice.text = "Esc • Voltar ao jogo"
	_refresh_actions()
	_buttons[0].grab_focus()
	return true

func close() -> void:
	if not _owns_pause:
		return
	_confirm.hide()
	_settings.hide()
	_overlay.hide()
	_owns_pause = false
	get_tree().paused = false

func _exit_tree() -> void:
	if _owns_pause:
		get_tree().paused = false
		_owns_pause = false

func _refresh_actions() -> void:
	_buttons[1].disabled = not _game.pause_menu_can_save()
	_buttons[2].disabled = not _game.pause_menu_can_load()

func _action(index: int) -> void:
	if not _owns_pause or _confirm.visible or _settings.visible:
		return
	match index:
		0:
			close()
		1:
			if _game.pause_menu_can_save():
				_notice.text = _game.pause_menu_checkpoint("save")
			else:
				_notice.text = "Salvar indisponível. Continue para concluir a ação pendente."
			_refresh_actions()
		2:
			if _game.pause_menu_can_load():
				_ask("Carregar o último save? O progresso atual não salvo será perdido.", _load)
		3:
			_fullscreen.set_pressed_no_signal(get_window().mode == Window.MODE_FULLSCREEN)
			_settings.popup_centered(Vector2i(270, 100))
		4:
			_ask("Voltar ao menu principal? O progresso não salvo será perdido.", _return_to_menu)

func _ask(message: String, callback: Callable) -> void:
	for connection in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(connection["callable"])
	_confirm.dialog_text = message
	_confirm.confirmed.connect(callback, CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(310, 110))

func _load() -> void:
	if not _owns_pause:
		return
	_notice.text = _game.pause_menu_checkpoint("load")
	_refresh_actions()

func _return_to_menu() -> void:
	if not _owns_pause:
		return
	var tree := get_tree()
	tree.set_meta("oz_menu_session", true)
	# Scene removal releases our pause in _exit_tree; if changing fails, remain paused.
	var error := tree.change_scene_to_file("res://scenes/main_menu.tscn")
	if error != OK:
		_notice.text = "Não foi possível retornar ao menu."

func _set_fullscreen(enabled: bool) -> void:
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
