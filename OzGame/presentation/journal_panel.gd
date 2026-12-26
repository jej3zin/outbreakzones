extends CanvasLayer
## Journal overlay; the game remains the authority for progress and event confirmation.
const Data = preload("res://presentation/journal_data.gd")
const INK := Color("#f0dfb9")
const MUTED := Color("#b3a58d")
const AMBER := Color("#e0ad54")
const GREEN := Color("#a6bd80")
const TABS := ["OBJETIVOS","REGISTRO","ANOTAÇÕES"]
var _game: Node
var _overlay: Control
var _panel: Panel
var _content: Control
var _tabs: Array[Button] = []
var _close_button: Button
var _date: Label
var _list: ItemList
var _detail: Label
var _note_input: LineEdit
var _notice: Label
var _delete_button: Button
var _data: RefCounted = Data.new()
var _current_tab := 0
var _rows: Array[Dictionary] = []
var _selected := -1
var _owns_pause := false
var _status: Dictionary = {}

func _ready() -> void:
	layer = 13
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0,0,0,0.64)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	_panel = Panel.new()
	_panel.size = Vector2(600,324)
	var theme_native := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Condensed","Liberation Sans Narrow","Noto Sans"])
	font.font_weight = 600
	theme_native.default_font = font
	theme_native.default_font_size = 10
	for kind in ["Button","Label","LineEdit","ItemList"]:
		theme_native.set_color("font_color",kind,INK)
		theme_native.set_color("font_hover_color",kind,INK)
		theme_native.set_color("font_focus_color",kind,INK)
		theme_native.set_color("font_disabled_color",kind,MUTED)
	for state in ["normal","hover","pressed","focus","disabled"]:
		theme_native.set_stylebox(state,"Button",_style("#292b27" if state in ["normal","disabled"] else "#68271f"))
	theme_native.set_stylebox("panel","ItemList",_style("#222520"))
	theme_native.set_stylebox("selected","ItemList",_style("#68271f"))
	theme_native.set_stylebox("selected_focus","ItemList",_style("#68271f"))
	theme_native.set_stylebox("normal","LineEdit",_style("#292b27"))
	_panel.theme = theme_native
	_panel.add_theme_stylebox_override("panel",_style("#171918"))
	_overlay.add_child(_panel)
	_overlay.resized.connect(_layout)
	_label(_panel,"DIÁRIO DO SOBREVIVENTE",Rect2(12,5,420,26),18)
	_close_button = _button(_panel,"F3 / ESC   FECHAR",Rect2(454,8,134,20),close)
	_date = _label(_panel,"",Rect2(12,34,576,17),10,MUTED)
	for i in TABS.size():
		var tab := _button(_panel,TABS[i],Rect2(12+i*192,56,188,24),_select_tab.bind(i))
		tab.toggle_mode = true
		_tabs.append(tab)
	_content = Control.new()
	_content.position = Vector2(12,88)
	_content.size = Vector2(576,224)
	_panel.add_child(_content)
	_overlay.hide()
	_layout()

func _style(color: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.border_color = Color("#8e7d5b")
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 4
	box.content_margin_right = 4
	return box

func _label(parent: Control, value: String, rect: Rect2, size_px: int, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

func _layout() -> void:
	var factor := minf(_overlay.size.x/640.0,_overlay.size.y/360.0)
	_panel.scale = Vector2.ONE*factor
	_panel.position = (_overlay.size-Vector2(600,324)*factor)*0.5

func is_open() -> bool:
	return _owns_pause and _overlay.visible

func open() -> bool:
	if _owns_pause or get_tree().paused or not _game.journal_can_open():
		return false
	_status = _game.journal_status_view()
	if _status.is_empty():
		return false
	_owns_pause = true
	get_tree().paused = true
	_overlay.show()
	_date.text = _status.stamp + "   •   Shelter DEV"
	_select_tab(0)
	_tabs[0].grab_focus()
	return true

func close() -> void:
	if not _owns_pause:
		return
	_overlay.hide()
	_owns_pause = false
	get_tree().paused = false

func _exit_tree() -> void:
	if _owns_pause:
		get_tree().paused = false
		_owns_pause = false

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _owns_pause and event.physical_keycode in [KEY_F3,KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()
	elif event.physical_keycode == KEY_F3 and open():
		get_viewport().set_input_as_handled()

func record(code: String, stamp: String) -> void:
	_data.record(code,stamp)

func reset() -> void:
	_data.reset()

func _select_tab(index: int) -> void:
	_current_tab = index
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_selected = -1
	if index == 0:
		_build_objectives()
	else:
		_build_records(index == 2)

func _build_objectives() -> void:
	var objectives := Data.goals(_status)
	var ready := 0
	_label(_content,"Sugestões opcionais • acompanham o estado atual da partida",Rect2(0,0,576,17),10,MUTED)
	for i in objectives.size():
		var row: Dictionary = objectives[i]
		var card := Panel.new()
		@warning_ignore("integer_division")
		card.position = Vector2((i%2)*290,23+(i/2)*58)
		card.size = Vector2(284,54)
		card.add_theme_stylebox_override("panel",_style("#242722"))
		_content.add_child(card)
		_label(card,row.title,Rect2(8,3,190,15),12)
		_label(card,"ATENDIDO" if row.done else "PENDENTE",Rect2(210,3,72,15),9,GREEN if row.done else AMBER)
		_label(card,row.detail,Rect2(8,19,270,16),11)
		_label(card,row.hint,Rect2(8,35,270,15),9,MUTED)
		if row.done:
			ready += 1
	_label(_content,"%d / %d condições atendidas • sem missões obrigatórias" % [ready,objectives.size()],Rect2(0,201,576,20),10,AMBER)

func _build_records(notes: bool) -> void:
	_rows = _data.notes() if notes else _data.events()
	_rows.reverse()
	_list = ItemList.new()
	_list.position = Vector2(0,0)
	_list.size = Vector2(348,164 if notes else 195)
	_list.add_theme_font_size_override("font_size",10)
	_list.item_selected.connect(_select_row)
	_content.add_child(_list)
	for row in _rows:
		_list.add_item(str(row.stamp)+"  •  "+str(row.text))
	_detail = _label(_content,"Selecione uma entrada." if not _rows.is_empty() else ("Nenhuma anotação." if notes else "Nenhum evento registrado."),Rect2(358,4,216,134 if notes else 188),11)
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if notes:
		_delete_button = _button(_content,"EXCLUIR ANOTAÇÃO",Rect2(358,142,216,23),_delete_note)
		_delete_button.disabled = true
		_note_input = LineEdit.new()
		_note_input.position = Vector2(0,171)
		_note_input.size = Vector2(440,24)
		_note_input.max_length = Data.MAX_NOTE_LENGTH
		_note_input.placeholder_text = "Escreva uma anotação pessoal..."
		_note_input.text_submitted.connect(func(_text: String): _add_note())
		_content.add_child(_note_input)
		_button(_content,"ADICIONAR",Rect2(448,171,128,24),_add_note)
		_notice = _label(_content,"%d/%d anotações • descartadas ao carregar ou sair" % [_rows.size(),Data.MAX_NOTES],Rect2(0,200,576,20),10,MUTED)
	else:
		_label(_content,"Últimos %d eventos confirmados • reinicia ao carregar ou sair" % Data.MAX_EVENTS,Rect2(0,200,576,20),10,MUTED)

func _select_row(index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	_selected = index
	var row: Dictionary = _rows[index]
	_detail.text = str(row.stamp)+"\n\n"+str(row.text)
	if _current_tab == 2:
		_delete_button.disabled = false

func _add_note() -> void:
	if not is_open() or _current_tab != 2:
		return
	var text := _note_input.text
	if not _data.add_note(text,_status.stamp):
		_notice.text = "Nota vazia, longa ou limite de anotações atingido."
		return
	_select_tab(2)
	_notice.text = "Anotação adicionada • descartada ao carregar ou sair"
	_note_input.grab_focus()

func _delete_note() -> void:
	if not is_open() or _current_tab != 2 or _selected < 0 or _selected >= _rows.size():
		return
	if _data.remove_note(_rows[_selected].id):
		_select_tab(2)
		_notice.text = "Anotação excluída."
