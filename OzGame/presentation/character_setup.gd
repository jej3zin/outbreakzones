extends Control
## Sandbox character draft with a live modular pixel preview.
signal back_requested
signal start_requested(draft: Dictionary)
const WALLPAPER = preload("res://art/menu/character_setup_norberg.webp")
const Avatar = preload("res://presentation/avatar_preview.gd")
const Mode = preload("res://presentation/new_game_mode.gd")
const BODIES := ["Masculino", "Feminino"]
const HAIRSTYLES := ["Curto", "Raspado", "Longo", "Preso"]
const CLOTHES := ["Casual", "Trabalho", "Esportivo"]
const DIRECTIONS := ["Frente", "Direita", "Costas", "Esquerda"]
var _name_field: LineEdit
var _body: OptionButton
var _skin_buttons: Array[Button] = []
var _hair_buttons: Array[Button] = []
var _hair_style: OptionButton
var _clothing: OptionButton
var _skin := 2
var _hair := 2
var _direction := 0
var _preview: TextureRect
var _direction_label: Label
var _start: Button
var _notice: Label
var _font: SystemFont

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = WALLPAPER
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["DejaVu Sans Condensed", "Liberation Sans Narrow", "Noto Sans"])
	_font.font_weight = 700
	_font.font_stretch = 90
	_caption("NOME", 170)
	_name_field = LineEdit.new()
	_name_field.name = "CharacterName"
	_place(_name_field, Rect2(68, 201, 516, 48))
	_name_field.max_length = 48
	_name_field.text = "Novo sobrevivente"
	_name_field.add_theme_stylebox_override("normal", _style(false))
	_name_field.add_theme_stylebox_override("focus", _style(false, true))
	_caption("MODELO CORPORAL", 266)
	_body = _options("Body", Rect2(68, 298, 516, 48), BODIES)
	_caption("TOM DE PELE", 360)
	_skin_buttons = _swatches(Avatar.SKINS, 96, 396, 6, true)
	_caption("CABELO", 469)
	_hair_style = _options("HairStyle", Rect2(68, 499, 516, 48), HAIRSTYLES)
	_caption("COR DO CABELO", 565)
	_hair_buttons = _swatches(Avatar.HAIRS, 148, 602, 4, false)
	_caption("VESTUÁRIO INICIAL", 676)
	_clothing = _options("Clothing", Rect2(68, 711, 516, 48), CLOTHES)
	var backdrop := ColorRect.new()
	backdrop.position = Vector2(1178, 224)
	backdrop.size = Vector2(408, 516)
	backdrop.color = Color("#101112b0")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_preview = TextureRect.new()
	_preview.name = "AvatarPreview"
	_preview.position = Vector2(1192, 240)
	_preview.size = Vector2(384, 384)
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview)
	var previous := _button("PreviousDirection", "◀", Rect2(1220, 673, 52, 49), false)
	var next := _button("NextDirection", "▶", Rect2(1499, 673, 52, 49), false)
	_direction_label = Label.new()
	_direction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_direction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_direction_label, Rect2(1272, 673, 227, 49))
	previous.pressed.connect(func(): _rotate(-1))
	next.pressed.connect(func(): _rotate(1))
	_notice = Label.new()
	_place(_notice, Rect2(68, 769, 516, 39))
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var back := _button("Back", "VOLTAR", Rect2(80, 812, 215, 66), false)
	_start = _button("Start", "INICIAR PARTIDA", Rect2(320, 812, 264, 66), true)
	_start.add_theme_font_size_override("font_size", 27)
	back.pressed.connect(func(): back_requested.emit())
	_start.pressed.connect(_submit)
	_name_field.text_changed.connect(func(_value): _validate())
	for field in [_body, _hair_style, _clothing]:
		field.item_selected.connect(func(_value): _refresh_preview())
	_refresh_preview()
	_validate()

func open(mode: StringName) -> bool:
	if not Mode.allows_character_creation(mode):
		hide()
		return false
	show()
	_name_field.grab_focus()
	return true

func draft() -> Dictionary:
	var value := _name_field.text.strip_edges()
	if value.is_empty():
		return {}
	return {"name": value, "body": _body.selected, "skin": _skin, "hair_style": _hair_style.selected,
		"hair_color": _hair, "clothes": _clothing.selected}

func _validate() -> void:
	_start.disabled = draft().is_empty()
	_notice.text = "Informe o nome do personagem." if _start.disabled else "Prévia: a aparência ainda não altera Shelter DEV."

func _submit() -> void:
	var value := draft()
	if not value.is_empty():
		start_requested.emit(value)

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()

func _rotate(delta: int) -> void:
	_direction = posmod(_direction + delta, DIRECTIONS.size())
	_refresh_preview()

func _choose_color(index: int, skin: bool) -> void:
	if skin:
		_skin = clampi(index, 0, Avatar.SKINS.size() - 1)
	else:
		_hair = clampi(index, 0, Avatar.HAIRS.size() - 1)
	_refresh_preview()

func _refresh_preview() -> void:
	var image := Avatar.render(_body.selected, _skin, _hair_style.selected, _hair, _clothing.selected, _direction)
	_preview.texture = ImageTexture.create_from_image(image)
	_direction_label.text = DIRECTIONS[_direction]
	for j in _skin_buttons.size():
		_skin_buttons[j].set_pressed_no_signal(j == _skin)
	for j in _hair_buttons.size():
		_hair_buttons[j].set_pressed_no_signal(j == _hair)

func _swatches(colors: Array, x: int, y: int, count: int, skin: bool) -> Array[Button]:
	var result: Array[Button] = []
	var group := ButtonGroup.new()
	for j in count:
		var button := Button.new()
		button.name = ("Skin" if skin else "HairColor") + str(j)
		button.tooltip_text = ("Tom de pele " if skin else "Cor do cabelo ") + str(j+1)
		button.toggle_mode = true
		button.button_group = group
		_place(button, Rect2(x + j * (80 if skin else 99), y, 60, 53))
		for state in ["normal", "hover", "pressed", "focus"]:
			var style := _style(false, state in ["pressed", "focus"])
			style.bg_color = Color(colors[j])
			style.draw_center = true
			style.border_color = Color("#ffe0a0") if state in ["pressed", "focus"] else Color("#8b7c65")
			style.set_border_width_all(4 if state in ["pressed", "focus"] else 2)
			button.add_theme_stylebox_override(state, style)
		button.pressed.connect(_choose_color.bind(j, skin))
		result.append(button)
	return result

func _caption(value: String, y: int) -> void:
	var label := Label.new()
	label.text = value
	_place(label, Rect2(68, y, 516, 30))
	label.add_theme_font_size_override("font_size", 24)

func _options(node_name: String, rect: Rect2, values: Array) -> OptionButton:
	var field := OptionButton.new()
	field.name = node_name
	_place(field, rect)
	field.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for value in values:
		field.add_item(value)
	field.select(0)
	for state in ["normal", "hover", "pressed"]:
		field.add_theme_stylebox_override(state, _style(false))
	field.add_theme_stylebox_override("focus", _style(false, true))
	return field

func _button(node_name: String, text_value: String, rect: Rect2, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	_place(button, rect)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, _style(primary, state != "normal"))
	button.add_theme_stylebox_override("focus", _style(primary, true))
	button.add_theme_stylebox_override("disabled", _style(false))
	return button

func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.add_theme_font_override("font", _font)
	control.add_theme_font_size_override("font_size", 29)
	control.add_theme_color_override("font_color", Color("#f0dfb9"))
	control.add_theme_color_override("font_hover_color", Color("#fff0d1"))
	control.add_theme_color_override("font_focus_color", Color("#fff0d1"))
	add_child(control)

func _style(primary: bool, focus: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#641817") if primary else Color("#181613")
	box.border_color = Color("#f0cb87") if focus else Color("#a69774")
	box.set_border_width_all(3 if focus else 2)
	box.set_corner_radius_all(5)
	box.content_margin_left = 10
	box.content_margin_right = 10
	return box
