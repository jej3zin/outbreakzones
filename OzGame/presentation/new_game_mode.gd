extends Control
## Entry screen: Sandbox uses Shelter DEV until the complete modes are implemented.
signal back_requested
signal advance_requested(mode: StringName)
const WALLPAPER = preload("res://art/menu/new_game_norberg.webp")
const STORY: StringName = &"story"
const SANDBOX: StringName = &"sandbox"
const STORY_PROTAGONIST := "Kohn Norberg"
var _selected: StringName = SANDBOX
var _history: Button
var _sandbox: Button
var _back: Button
var _advance: Button
var _font: SystemFont

static func allows_character_creation(mode: StringName) -> bool:
	return mode == SANDBOX

static func is_playable(mode: StringName) -> bool:
	# Only the Shelter DEV Sandbox bridge exists. Never start Story as a substitute.
	return mode == SANDBOX

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["DejaVu Sans Condensed", "Liberation Sans Narrow", "Noto Sans"])
	_font.font_weight = 800
	_font.font_stretch = 85
	var background := TextureRect.new()
	background.texture = WALLPAPER
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_history = _card("Story", "HISTÓRIA", "Acompanhe a história de Kohn.", "EM DESENVOLVIMENTO", Vector2(23, 216), false)
	_history.tooltip_text = "Protagonista: " + STORY_PROTAGONIST
	_sandbox = _card("Sandbox", "SOBREVIVÊNCIA LIVRE", "Explore, sobreviva e construa.", "SHELTER DEV", Vector2(23, 478), true)
	_sandbox.tooltip_text = "Sobrevivência Livre (Sandbox) — Shelter DEV"
	_sandbox.pressed.connect(_choose_sandbox)
	_back = _button("Back", "VOLTAR", Rect2(31, 813, 173, 64), false)
	_advance = _button("Advance", "AVANÇAR", Rect2(224, 813, 215, 64), true)
	_back.pressed.connect(func(): back_requested.emit())
	_advance.pressed.connect(_advance_selected)
	# Explicit keyboard navigation, avoiding the disabled Story panel and hidden main menu.
	_sandbox.focus_neighbor_bottom = _advance.get_path()
	_advance.focus_neighbor_top = _sandbox.get_path()
	_advance.focus_neighbor_left = _back.get_path()
	_back.focus_neighbor_right = _advance.get_path()
	_back.focus_neighbor_top = _sandbox.get_path()

func open() -> void:
	_selected = SANDBOX
	show()
	_sandbox.grab_focus()

func _choose_sandbox() -> void:
	_selected = SANDBOX

func _advance_selected() -> void:
	if is_playable(_selected):
		advance_requested.emit(_selected)

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()

func _card(node_name: String, title: String, description: String, status: String, at: Vector2, enabled: bool) -> Button:
	var button := _button(node_name, "", Rect2(at, Vector2(416, 230)), enabled)
	button.disabled = not enabled
	var color := Color("#f0dfb9") if enabled else Color("#aaa08c")
	_label(button, title, Rect2(15, 23, 386, 68), 35, color, true)
	_label(button, description, Rect2(15, 94, 386, 42), 23, color, false)
	var line := ColorRect.new()
	line.position = Vector2(29, 154)
	line.size = Vector2(358, 2)
	line.color = Color("#a6977460")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	_label(button, status, Rect2(15, 169, 386, 42), 21, color, true)
	return button

func _label(parent: Control, value: String, rect: Rect2, font_size: int, color: Color, bold: bool) -> void:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", _font)
	# Prevent clipping on systems using a wider fallback font.
	while label.get_minimum_size().x > rect.size.x and font_size > 15:
		font_size -= 1
		label.add_theme_font_size_override("font_size", font_size)
	label.size = rect.size
	parent.add_child(label)

func _button(node_name: String, value: String, rect: Rect2, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", Color("#f0dfb9"))
	button.add_theme_color_override("font_hover_color", Color("#fff0d1"))
	button.add_theme_color_override("font_focus_color", Color("#fff0d1"))
	button.add_theme_color_override("font_pressed_color", Color("#fff0d1"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, _style(primary, state))
	add_child(button)
	return button

func _style(primary: bool, state: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#151411e8") if not primary else Color("#641817ed")
	box.border_color = Color("#80745e") if not primary else Color("#b28a55")
	box.set_border_width_all(3)
	box.set_corner_radius_all(7)
	if state == "disabled":
		box.bg_color = Color("#111111ee")
		box.border_color = Color("#615b50")
	elif state == "hover" or state == "pressed":
		box.bg_color = Color("#39312ae8") if not primary else Color("#86261fee")
		box.border_color = Color("#dec294")
	elif state == "focus":
		# Transparent center: focus ring does not cover native card labels.
		box.draw_center = false
		box.border_color = Color("#f0cb87")
		box.set_border_width_all(4)
	return box
