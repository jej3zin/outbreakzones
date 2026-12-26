extends CanvasLayer
## Native backpack presentation. All item transactions remain owned by SurvivalSession.
const Catalog = preload("res://survival/item_catalog.gd")
const Foods = preload("res://survival/food_catalog.gd")
const Loot = preload("res://survival/loot_visual.gd")
const PLAYER = preload("res://assets/foundation/player_64.svg")
const INK := Color("#f0dfb9")
const MUTED := Color("#aa9d85")
const AMBER := Color("#d8a753")
const IDS := ["food","water","bandage","food_fresh","food_carrot","food_corn","food_dried","cloth","wood","stone","scrap","seed","seed_carrot","seed_corn"]
const NAMES := ["Comida","Água","Bandagem","Vegetal","Cenoura","Milho","Comida seca","Tecido","Madeira","Pedra","Sucata","Sementes","Sem. cenoura","Sem. milho"]
const FILTERS := ["TODOS","COMIDA","MEDICINA","MATERIAIS","SEMENTES"]
var _game: Node
var _overlay: Control
var _panel: Panel
var _grid: Control
var _filters: Array[Button] = []
var _slot_buttons: Array[Button] = []
var _mass: Label
var _volume: Label
var _mass_bar: ProgressBar
var _volume_bar: ProgressBar
var _details: Label
var _notice: Label
var _use: Button
var _close: Button
var _view: Dictionary = {}
var _selected := ""
var _filter := 0
var _owns_pause := false

static func category(id: String) -> int:
	if id == "water" or Foods.RELIEF.has(id):
		return 1
	if id == "bandage":
		return 2
	if id.begins_with("seed"):
		return 4
	return 3

static func use_text(id: String) -> String:
	if id == "water":
		return "BEBER"
	if Foods.RELIEF.has(id):
		return "COMER"
	if id == "bandage":
		return "USAR BANDAGEM"
	return ""

static func compose(pack: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	var mass := 0
	var volume := 0
	var counts: Dictionary = pack.get("counts", {})
	for i in IDS.size():
		var id: String = IDS[i]
		var amount: int = counts.get(id, 0)
		if amount <= 0:
			continue
		var item: Dictionary = Catalog.definition(id)
		var unit_mass: int = item["mass_g"]
		var unit_volume: int = item["volume_ml"]
		mass += amount * unit_mass
		volume += amount * unit_volume
		var freshness := ""
		if id in Foods.IDS and pack.get("freshness", {}).has(id):
			if pack.get("schema") == 3:
				freshness = "Validade: %dh sem refrig." % Foods.remaining_hours(pack.freshness, id)
			else:
				freshness = "%d dias de validade" % Foods.remaining_days(pack.freshness, id)
		rows.append({"id":id,"name":NAMES[i],"amount":amount,"mass_g":unit_mass,"volume_ml":unit_volume,"category":category(id),"freshness":freshness})
	return {"rows":rows,"mass_g":mass,"volume_ml":volume,"mass_limit_g":int(pack.get("mass_limit_g",0)),"volume_limit_ml":int(pack.get("volume_limit_ml",0))}

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.60)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	_panel = Panel.new()
	_panel.size = Vector2(600, 324)
	var theme_native := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Condensed","Liberation Sans Narrow","Noto Sans"])
	font.font_weight = 600
	theme_native.default_font = font
	theme_native.default_font_size = 10
	for kind in ["Button","Label"]:
		theme_native.set_color("font_color",kind,INK)
		theme_native.set_color("font_hover_color",kind,INK)
		theme_native.set_color("font_focus_color",kind,INK)
		theme_native.set_color("font_disabled_color",kind,MUTED)
	for state in ["normal","hover","pressed","focus","disabled"]:
		theme_native.set_stylebox(state,"Button",_style("#2b2b29" if state in ["normal","disabled"] else "#67241e"))
	_panel.theme = theme_native
	_panel.add_theme_stylebox_override("panel",_style("#171918"))
	_overlay.add_child(_panel)
	_overlay.resized.connect(_layout)
	_label(_panel,"INVENTÁRIO",Rect2(12,5,330,26),18)
	_close = _button(_panel,"TAB / ESC   FECHAR",Rect2(454,8,134,20),close)
	_box(Rect2(10,39,123,273))
	_box(Rect2(139,39,300,273))
	_box(Rect2(445,39,145,273))
	_label(_panel,"EQUIPAMENTOS",Rect2(18,45,112,18),12)
	var sprite := TextureRect.new()
	sprite.texture = PLAYER
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.position = Vector2(26,68)
	sprite.size = Vector2(90,90)
	_panel.add_child(sprite)
	_label(_panel,"Mão principal",Rect2(18,160,113,14),9,MUTED)
	_label(_panel,"DESARMADO",Rect2(18,175,113,19),12)
	_label(_panel,"Vestuário e acessórios",Rect2(18,202,112,15),9,MUTED)
	_label(_panel,"Ainda não integrados",Rect2(18,218,112,15),9,MUTED)
	_label(_panel,"CARGA",Rect2(18,240,112,15),11)
	_mass = _label(_panel,"",Rect2(18,256,112,12),10)
	_mass_bar = _bar(Rect2(18,269,107,4))
	_volume = _label(_panel,"",Rect2(18,279,112,12),10)
	_volume_bar = _bar(Rect2(18,292,107,4))
	_label(_panel,"MOCHILA / CARGA",Rect2(148,43,285,20),13)
	var widths := [44,56,57,69,60]
	var x := 147
	for i in FILTERS.size():
		var w: int = widths[i]
		var button := _button(_panel,FILTERS[i],Rect2(x,67,w,21),_select_filter.bind(i))
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size",8)
		_filters.append(button)
		x += w
	_grid = Control.new()
	_grid.position = Vector2(147,94)
	_grid.size = Vector2(284,208)
	_panel.add_child(_grid)
	_label(_panel,"ITEM SELECIONADO",Rect2(453,45,129,20),11)
	_details = _label(_panel,"",Rect2(453,72,128,147),11)
	_details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_use = _button(_panel,"USAR",Rect2(453,226,129,27),_use_selected)
	_notice = _label(_panel,"",Rect2(453,258,129,46),9,AMBER)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay.hide()
	_layout()

func _style(color: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.border_color = Color("#8e7d5b")
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 3
	box.content_margin_right = 3
	return box

func _box(rect: Rect2) -> void:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel",_style("#232522"))
	_panel.add_child(panel)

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

func _bar(rect: Rect2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = rect.position
	bar.size = rect.size
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",_style("#393b37"))
	bar.add_theme_stylebox_override("fill",_style("#b98d43"))
	_panel.add_child(bar)
	return bar

func _layout() -> void:
	var factor := minf(_overlay.size.x / 640.0,_overlay.size.y / 360.0)
	_panel.scale = Vector2.ONE * factor
	_panel.position = (_overlay.size - Vector2(600,324)*factor)*0.5

func open() -> bool:
	if _owns_pause or get_tree().paused or not _game.inventory_can_open():
		return false
	_view = compose(_game.inventory_pack_view())
	if _view.mass_limit_g <= 0 or _view.volume_limit_ml <= 0:
		return false
	_owns_pause = true
	get_tree().paused = true
	_selected = ""
	_filter = 0
	_notice.text = ""
	_overlay.show()
	_refresh()
	_close.grab_focus()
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

func is_open() -> bool:
	return _owns_pause and _overlay.visible

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _owns_pause and event.physical_keycode in [KEY_TAB,KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()
	elif event.physical_keycode == KEY_TAB and open():
		get_viewport().set_input_as_handled()

func _select_filter(index: int) -> void:
	_filter = index
	_selected = ""
	_notice.text = ""
	_refresh()

func _select_item(id: String) -> void:
	_selected = id
	_notice.text = ""
	_refresh()

func _refresh() -> void:
	_view = compose(_game.inventory_pack_view())
	_mass.text = "%.2f / %.2f kg" % [_view.mass_g/1000.0,_view.mass_limit_g/1000.0]
	_volume.text = "%.2f / %.2f L" % [_view.volume_ml/1000.0,_view.volume_limit_ml/1000.0]
	_mass_bar.value = 100.0*_view.mass_g/maxi(1,_view.mass_limit_g)
	_volume_bar.value = 100.0*_view.volume_ml/maxi(1,_view.volume_limit_ml)
	for i in _filters.size():
		_filters[i].set_pressed_no_signal(i == _filter)
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_slot_buttons.clear()
	var index := 0
	var selected: Dictionary = {}
	var selected_button: Button
	for row in _view.rows:
		if _filter != 0 and row.category != _filter:
			continue
		var id: String = row.id
		if id == _selected:
			selected = row
		@warning_ignore("integer_division")
		var rect := Rect2((index%3)*95,(index/3)*40,92,38)
		var button := _button(_grid,"",rect,_select_item.bind(id))
		button.toggle_mode = true
		button.set_pressed_no_signal(id == _selected)
		if id == _selected:
			selected_button = button
		var texture: Texture2D = Loot.ICONS.get(id)
		if texture == null and Foods.RELIEF.has(id):
			texture = Loot.ICONS["food"]
		if texture != null:
			var icon := TextureRect.new()
			icon.texture = texture
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.position = Vector2(4,7)
			icon.size = Vector2(22,22)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(icon)
		else:
			_label(button,"SE",Rect2(4,6,22,24),10,AMBER)
		_label(button,row.name,Rect2(28,2,62,16),9)
		_label(button,"×%d" % row.amount,Rect2(28,19,62,15),10,AMBER)
		_slot_buttons.append(button)
		index += 1
	if index == 0:
		_label(_grid,"Nenhum item nesta categoria.",Rect2(5,45,270,26),11,MUTED)
	if selected.is_empty():
		_selected = ""
		_details.text = "Selecione um item da mochila."
		_use.disabled = true
		_use.text = "USAR"
	else:
		_details.text = "%s\n\nQuantidade: %d\nPeso un.: %.2f kg\nVolume un.: %.2f L\n\n%s" % [selected.name,selected.amount,selected.mass_g/1000.0,selected.volume_ml/1000.0,selected.freshness]
		var action := use_text(_selected)
		_use.text = action if not action.is_empty() else "SEM AÇÃO DIRETA"
		_use.disabled = action.is_empty()
		if is_open() and is_instance_valid(selected_button):
			selected_button.grab_focus()

func _use_selected() -> void:
	if not is_open() or _selected.is_empty() or use_text(_selected).is_empty():
		return
	var success: bool = _game.inventory_use(_selected)
	_refresh()
	_notice.text = "Item utilizado." if success else "Ação indisponível nesta condição."
