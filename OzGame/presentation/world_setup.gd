extends Control
## Sandbox configuration draft; no gameplay changes until world generation supports it.
signal back_requested
signal advance_requested(draft: Dictionary)
const WALLPAPER = preload("res://art/menu/world_setup_norberg.webp")
const Calendar = preload("res://world/calendar.gd")
const Clock = preload("res://core/world_clock.gd")
const DIFFICULTIES := ["Fácil", "Normal", "Difícil", "Pesadelo", "Letal"]
const REGIONS := ["Boa Vista", "São João", "Santa Helena", "Monte Azul", "Vila Aurora"]
const MAX_SEED := 2147483647
var _name_field: LineEdit
var _seed: LineEdit
var _date: OptionButton
var _region: OptionButton
var _difficulty: OptionButton
var _advance: Button
var _back: Button
var _notice: Label
var _calendar_dialog: AcceptDialog
var _year: SpinBox
var _month: OptionButton
var _day: SpinBox
var _custom_day := 0
var _date_choice := 0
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
	_caption("NOME DO MUNDO", 174)
	_name_field = _edit("WorldName", Rect2(68, 205, 516, 47))
	_name_field.max_length = 48
	_name_field.text = "Meu mundo"
	_caption("SEMENTE", 272)
	_seed = _edit("Seed", Rect2(68, 303, 435, 47))
	_seed.max_length = 10
	_seed.placeholder_text = "Aleatória"
	var random := _button("RandomSeed", "⚄", Rect2(517, 302, 67, 48), false)
	random.tooltip_text = "Sortear semente"
	random.pressed.connect(_random_seed)
	_caption("INÍCIO DA PARTIDA", 370)
	_date = _options("StartDate", Rect2(68, 401, 516, 47), ["14 dias antes do surto", "No início do surto", "Data personalizada…"])
	_date.item_selected.connect(_choose_date)
	_caption("LOCAL INICIAL", 468)
	_region = _options("Region", Rect2(68, 499, 516, 47), REGIONS)
	_caption("DIFICULDADE", 566)
	_difficulty = _options("Difficulty", Rect2(68, 597, 516, 47), DIFFICULTIES)
	_difficulty.select(1)
	_caption("PROPAGAÇÃO DA PRAGA", 664)
	var spread := Label.new()
	spread.text = "Paciente zero • Regional"
	spread.position = Vector2(80, 699)
	spread.size = Vector2(490, 44)
	spread.add_theme_font_size_override("font_size", 28)
	spread.add_theme_color_override("font_color", Color("#f0dfb9"))
	add_child(spread)
	_notice = Label.new()
	_notice.position = Vector2(68, 755)
	_notice.size = Vector2(516, 46)
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.add_theme_color_override("font_color", Color("#eacda6"))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_notice)
	_back = _button("Back", "VOLTAR", Rect2(87, 810, 211, 68), false)
	_advance = _button("Advance", "AVANÇAR", Rect2(324, 810, 250, 68), true)
	_back.pressed.connect(func(): back_requested.emit())
	_advance.pressed.connect(_advance_draft)
	_name_field.text_changed.connect(func(_value): _validate())
	_seed.text_changed.connect(func(_value): _validate())
	_create_calendar_dialog()
	_validate()

func open() -> void:
	show()
	_name_field.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()

static func valid_seed(value: String) -> bool:
	# Empty means "random"; keep numeric seed bounded and reject signs/whitespace.
	if value.is_empty():
		return true
	if value.length() > 10:
		return false
	for character in value:
		if character not in "0123456789":
			return false
	return value.to_int() <= MAX_SEED

static func calendar_index(year: int, month: int, day: int) -> int:
	if year < 1 or year > 10000:
		return -1
	var offset := (year - 1) * Calendar.YEAR_DAYS
	if month == 0 and day == 0:
		offset += Calendar.NEUTRAL_INDEX
	elif month >= 1 and month <= Calendar.MONTHS_PER_YEAR and day >= 1 and day <= Calendar.DAYS_PER_MONTH:
		offset += (month - 1) * Calendar.DAYS_PER_MONTH + day - 1
	else:
		return -1
	return offset if offset <= Clock.MAX_DAY_INDEX else -1

func draft() -> Dictionary:
	var name_value := _name_field.text.strip_edges()
	if name_value.is_empty() or not valid_seed(_seed.text):
		return {}
	return {"name": name_value, "seed": null if _seed.text.is_empty() else _seed.text.to_int(),
		"start": ["pre_outbreak_14", "outbreak_start", "calendar"][_date_choice],
		"day_index": _custom_day if _date_choice == 2 else null,
		"region": REGIONS[_region.selected], "difficulty": DIFFICULTIES[_difficulty.selected],
		"spread": "regional_patient_zero"}

func _validate() -> void:
	_advance.disabled = draft().is_empty()
	_notice.text = "Preencha nome e semente válida (0–2147483647)." if _advance.disabled else "Prévia: os ajustes ainda não alteram Shelter DEV."

func _random_seed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed.text = str(rng.randi_range(0, MAX_SEED))
	_validate()

func _advance_draft() -> void:
	var config := draft()
	if not config.is_empty():
		advance_requested.emit(config)

func _choose_date(index: int) -> void:
	if index != 2:
		_date_choice = index
		return
	_calendar_dialog.popup_centered(Vector2i(410, 300))

func _create_calendar_dialog() -> void:
	_calendar_dialog = AcceptDialog.new()
	_calendar_dialog.title = "Calendário de OZ"
	_calendar_dialog.ok_button_text = "Confirmar data"
	add_child(_calendar_dialog)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(350, 230)
	_calendar_dialog.add_child(box)
	_year = SpinBox.new()
	_year.min_value = 1
	_year.max_value = 10000
	_year.value = 1
	_year.prefix = "Ano "
	box.add_child(_year)
	_month = OptionButton.new()
	for value in Calendar.MONTH_NAMES:
		_month.add_item(value)
	_month.add_item(Calendar.NEUTRAL_NAME)
	box.add_child(_month)
	_day = SpinBox.new()
	_day.min_value = 1
	_day.max_value = Calendar.DAYS_PER_MONTH
	_day.value = 1
	_day.prefix = "Dia "
	box.add_child(_day)
	_month.item_selected.connect(func(index): _day.editable = index != Calendar.MONTHS_PER_YEAR)
	_calendar_dialog.confirmed.connect(_confirm_calendar)
	_calendar_dialog.canceled.connect(func(): _date.select(_date_choice))

func _confirm_calendar() -> void:
	var neutral := _month.selected == Calendar.MONTHS_PER_YEAR
	var index := calendar_index(int(_year.value), 0 if neutral else _month.selected + 1, 0 if neutral else int(_day.value))
	if index < 0:
		_date.select(_date_choice)
		return
	_custom_day = index
	_date_choice = 2
	_date.set_item_text(2, Calendar.label_at(index))
	_date.select(2)

func _caption(value: String, y: int) -> void:
	var label := Label.new()
	label.text = value
	label.position = Vector2(68, y)
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color("#e9d5af"))
	add_child(label)

func _edit(node_name: String, rect: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.name = node_name
	_layout(field, rect)
	field.add_theme_stylebox_override("normal", _style(false))
	field.add_theme_stylebox_override("focus", _style(false, true))
	field.add_theme_color_override("font_placeholder_color", Color("#b8ab93"))
	return field

func _options(node_name: String, rect: Rect2, values: Array) -> OptionButton:
	var field := OptionButton.new()
	field.name = node_name
	_layout(field, rect)
	field.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for value in values:
		field.add_item(value)
	field.select(0)
	for state in ["normal", "hover", "pressed"]:
		field.add_theme_stylebox_override(state, _style(false))
	field.add_theme_stylebox_override("focus", _style(false, true))
	return field

func _button(node_name: String, value: String, rect: Rect2, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = value
	_layout(button, rect)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, _style(primary, state != "normal"))
	button.add_theme_stylebox_override("disabled", _style(false))
	button.add_theme_stylebox_override("focus", _style(primary, true))
	return button

func _layout(control: Control, rect: Rect2) -> void:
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
	box.border_color = Color("#eed2a1") if focus else Color("#a69774")
	box.set_border_width_all(2)
	box.set_corner_radius_all(5)
	box.content_margin_left = 14
	box.content_margin_right = 14
	if focus:
		box.draw_center = false
	return box
