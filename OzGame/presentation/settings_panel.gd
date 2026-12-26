extends Control
## Shared native overlay. The draft never modifies live state until Apply.
const Policy = preload("res://presentation/settings_policy.gd")
const TABS := ["VÍDEO", "ÁUDIO", "CONTROLES", "INTERFACE"]
const CREAM := Color("#f0dfb9")
const MUTED := Color("#ad9f87")
const DESIGN := Vector2(940, 740)
var _shell: Panel
var _content: Control
var _tab_buttons: Array[Button] = []
var _apply_button: Button
var _status: Label
var _confirm: ConfirmationDialog
var _draft: Dictionary = {}
var _previous: Dictionary = {}
var _tab := 0
var _gameplay := false
var _pending := false
var _deadline := 0
var _original_mode: int
var _original_size: Vector2i
var _original_position: Vector2i
var _resolution: OptionButton
var _reset: Button
var _back: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_shell = Panel.new()
	_shell.size = DESIGN
	var theme_native := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Condensed", "Liberation Sans Narrow", "Noto Sans"])
	theme_native.default_font = font
	theme_native.default_font_size = 25
	for kind in ["Button", "OptionButton", "CheckButton", "Label", "PopupMenu"]:
		theme_native.set_color("font_color", kind, CREAM)
		theme_native.set_color("font_hover_color", kind, CREAM)
		theme_native.set_color("font_focus_color", kind, CREAM)
		theme_native.set_color("font_disabled_color", kind, MUTED)
	for kind in ["Button", "OptionButton"]:
		theme_native.set_stylebox("normal", kind, _style("#292826"))
		theme_native.set_stylebox("hover", kind, _style("#51302a"))
		theme_native.set_stylebox("pressed", kind, _style("#73231d"))
		theme_native.set_stylebox("disabled", kind, _style("#242321"))
		theme_native.set_stylebox("focus", kind, _style("#73231d"))
	_shell.theme = theme_native
	_shell.add_theme_stylebox_override("panel", _style("#1b1b19", 2))
	add_child(_shell)
	_label(_shell, "CONFIGURAÇÕES", Rect2(28, 18, 880, 58), 38)
	for i in TABS.size():
		var tab := _button(_shell, TABS[i], Rect2(28 + i * 222, 89, 218, 50), _select_tab.bind(i))
		tab.toggle_mode = true
		_tab_buttons.append(tab)
	_content = Control.new()
	_content.position = Vector2(28, 159)
	_content.size = Vector2(884, 450)
	_shell.add_child(_content)
	_status = _label(_shell, "", Rect2(28, 611, 880, 45), 20)
	_back = _button(_shell, "VOLTAR", Rect2(28, 665, 195, 48), hide)
	_reset = _button(_shell, "RESTAURAR PADRÕES", Rect2(237, 665, 342, 48), _restore_defaults)
	_apply_button = _button(_shell, "APLICAR", Rect2(593, 665, 319, 48), _apply)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Manter alterações de vídeo?"
	_confirm.ok_button_text = "Manter"
	_confirm.cancel_button_text = "Reverter"
	_confirm.exclusive = true
	add_child(_confirm)
	_confirm.confirmed.connect(_keep)
	_confirm.canceled.connect(_rollback)
	resized.connect(_layout)
	visibility_changed.connect(_visibility)
	_layout()
	hide()

func _style(color: String, border: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.border_color = Color("#9b8257")
	box.set_border_width_all(border)
	box.set_corner_radius_all(4)
	box.content_margin_left = 10
	box.content_margin_right = 10
	return box

func _layout() -> void:
	var factor := minf(size.x / 1020.0, size.y / 800.0)
	_shell.scale = Vector2.ONE * factor
	_shell.position = (size - DESIGN * factor) * 0.5

func _label(parent: Control, value: String, rect: Rect2, font_size: int = 25) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _button(parent: Control, value: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func open(gameplay: bool) -> void:
	_gameplay = gameplay
	_draft = Policy.current(get_tree())
	_select_tab(0)
	show()
	_tab_buttons[0].grab_focus()

func _visibility() -> void:
	if not visible and _pending:
		_rollback()

func _select_tab(tab: int) -> void:
	_tab = tab
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	match tab:
		0:
			_choice("Modo de exibição", 0, ["Janela", "Tela cheia"], int(_draft.fullscreen), _set_fullscreen)
			var choices: Array[String] = []
			for resolution in Policy.RESOLUTIONS:
				choices.append("%d × %d" % [resolution.x, resolution.y])
			_resolution = _choice("Resolução da janela", 1, choices, _draft.resolution, _set_value.bind("resolution"))
			_resolution.disabled = _draft.fullscreen
			_choice("Limite de FPS", 2, ["30", "60", "120", "Sem limite"], Policy.FPS.find(_draft.fps), _set_fps)
			_toggle("Sincronização vertical (VSync)", 3, "vsync")
			_toggle("Escala inteira (pixel art no jogo)", 4, "integer_scale")
			_label(_content, "Tela cheia usa a resolução nativa do monitor.", Rect2(0, 365, 884, 44), 21)
		1:
			_label(_content, "Volume geral", Rect2(0, 0, 390, 54))
			var slider := HSlider.new()
			slider.min_value = 0
			slider.max_value = 100
			slider.step = 1
			slider.value = _draft.master
			slider.position = Vector2(405, 0)
			slider.size = Vector2(360, 54)
			_content.add_child(slider)
			var value := _label(_content, "%d%%" % _draft.master, Rect2(780, 0, 104, 54))
			slider.value_changed.connect(func(level: float): _set_value(int(level), "master"); value.text = "%d%%" % int(level))
			var categories := ["Música", "Efeitos", "Ambiente", "Voz"]
			for i in categories.size():
				_disabled_row(categories[i], i + 1, "Em desenvolvimento")
			_label(_content, "O conteúdo sonoro do jogo ainda será integrado.", Rect2(0, 365, 884, 44), 21)
		2:
			var names := ["Mover para cima", "Mover para esquerda", "Mover para baixo", "Mover para direita", "Correr", "Agachar"]
			for i in Policy.ACTIONS.size():
				var keys: Array = Policy.MOVEMENT if i < 4 else Policy.MODIFIERS
				var titles: Array[String] = []
				for key in keys:
					titles.append(OS.get_keycode_string(key))
				_choice(names[i], i, titles, keys.find(_draft.bindings[Policy.ACTIONS[i]]), _set_binding.bind(i))
		3:
			_toggle("Exibir HUD de sobrevivência", 0, "hud")
			_disabled_row("Idioma", 1, "Português (Brasil)")
			_disabled_row("Escala da interface", 2, "Em desenvolvimento")
			_disabled_row("Tamanho da fonte", 3, "Em desenvolvimento")
			_label(_content, "F1 mantém acesso ao diagnóstico de desenvolvimento.", Rect2(0, 310, 884, 44), 21)
	_update()

func _choice(title: String, row: int, values: Array, selected: int, callback: Callable) -> OptionButton:
	_label(_content, title, Rect2(0, row * 68, 492, 54), 24)
	var option := OptionButton.new()
	option.position = Vector2(500, row * 68)
	option.size = Vector2(384, 54)
	for item in values:
		option.add_item(str(item))
	option.select(selected)
	option.item_selected.connect(callback)
	_content.add_child(option)
	return option

func _toggle(title: String, row: int, key: String) -> void:
	_choice(title, row, ["Desativado", "Ativado"], int(_draft[key]), _set_bool.bind(key))

func _disabled_row(title: String, row: int, value: String) -> void:
	var disabled := _choice(title, row, [value], 0, func(_index: int): pass)
	disabled.disabled = true

func _set_bool(value: int, key: String) -> void:
	_set_value(value == 1, key)

func _set_fullscreen(value: int) -> void:
	_set_bool(value, "fullscreen")
	_resolution.disabled = _draft.fullscreen

func _set_fps(index: int) -> void:
	_set_value(Policy.FPS[index], "fps")

func _set_binding(index: int, row: int) -> void:
	var keys: Array = Policy.MOVEMENT if row < 4 else Policy.MODIFIERS
	_draft.bindings[Policy.ACTIONS[row]] = keys[index]
	_update()

func _set_value(value: Variant, key: String) -> void:
	_draft[key] = value
	_update()

func _restore_defaults() -> void:
	_draft = Policy.defaults()
	_select_tab(_tab)

func _update() -> void:
	var valid := Policy.valid(_draft)
	_apply_button.disabled = not valid or _draft == Policy.current(get_tree()) or _pending
	_status.text = "Teclas duplicadas. Escolha uma tecla diferente." if not valid else ("Alterações não aplicadas." if not _apply_button.disabled else "")

func _apply() -> void:
	if _pending or not Policy.valid(_draft):
		return
	_previous = Policy.current(get_tree())
	_original_mode = get_window().mode
	_original_size = get_window().size
	_original_position = get_window().position
	var video_changed: bool = _draft.fullscreen != _previous.fullscreen or _draft.resolution != _previous.resolution or _draft.vsync != _previous.vsync or _draft.integer_scale != _previous.integer_scale
	Policy.apply(get_tree(), _draft, _gameplay, video_changed)
	if video_changed:
		_pending = true
		_deadline = Time.get_ticks_msec() + 15000
		_confirm.dialog_text = "Reverter automaticamente em 15 segundos."
		_confirm.popup_centered(Vector2i(380, 130))
	else:
		_save()

func _save() -> void:
	if Policy.write(_draft) != OK:
		_restore_live()
		_status.text = "Não foi possível salvar. Configurações anteriores restauradas."
		return
	_update()
	_status.text = "Configurações salvas."

func _keep() -> void:
	if _pending:
		_pending = false
		_save()

func _restore_live() -> void:
	Policy.apply(get_tree(), _previous, _gameplay, true)
	if DisplayServer.get_name() != "headless":
		get_window().mode = _original_mode
		if _original_mode == Window.MODE_WINDOWED:
			get_window().size = _original_size
			get_window().position = _original_position

func _rollback() -> void:
	if not _pending:
		return
	_pending = false
	_confirm.hide()
	_restore_live()
	_draft = _previous.duplicate(true)
	_select_tab(_tab)
	_status.text = "Alterações revertidas."

func _process(_delta: float) -> void:
	if _pending:
		var seconds := ceili((_deadline - Time.get_ticks_msec()) / 1000.0)
		if seconds <= 0:
			_rollback()
		else:
			_confirm.dialog_text = "Reverter automaticamente em %d segundos." % seconds

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _pending:
			_rollback()
		else:
			hide()
