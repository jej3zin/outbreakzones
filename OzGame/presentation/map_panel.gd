extends CanvasLayer
## Paused local map, using only discovered static chunks and own player position.
const Data = preload("res://presentation/map_data.gd")
const Terrain = preload("res://world/terrain.gd")
const INK := Color("#f0dfb9")
const MUTED := Color("#b3a58d")
const AMBER := Color("#e0ad54")
const BLUE := Color("#7ed7e5")
const ZOOMS := [1,2,4]
var _game: Node
var _overlay: Control
var _panel: Panel
var _surface: Control
var _info: Label
var _marker_info: Label
var _notice: Label
var _zoom_info: Label
var _clear_button: Button
var _close_button: Button
var _data: RefCounted = Data.new()
var _texture: ImageTexture
var _chart_revision := -1
var _origin := Vector2.ZERO
var _zoom_index := 2
var _player := Vector2.ZERO
var _floor := 0
var _base: Variant = null
var _owns_pause := false

func _ready() -> void:
	layer = 12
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
	var native_theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Condensed","Liberation Sans Narrow","Noto Sans"])
	font.font_weight = 600
	native_theme.default_font = font
	native_theme.default_font_size = 10
	for kind in ["Button","Label"]:
		native_theme.set_color("font_color",kind,INK)
		native_theme.set_color("font_hover_color",kind,INK)
		native_theme.set_color("font_focus_color",kind,INK)
	for state in ["normal","hover","pressed","focus","disabled"]:
		native_theme.set_stylebox(state,"Button",_style("#292b27" if state in ["normal","disabled"] else "#68271f"))
	_panel.theme = native_theme
	_panel.add_theme_stylebox_override("panel",_style("#171918"))
	_overlay.add_child(_panel)
	_overlay.resized.connect(_layout)
	_label("MAPA LOCAL",Rect2(12,5,340,26),18)
	_close_button = _button("F4 / ESC   FECHAR",Rect2(454,8,134,20),close)
	var frame := Panel.new()
	frame.position = Vector2(10,37)
	frame.size = Vector2(280,278)
	frame.add_theme_stylebox_override("panel",_style("#212421"))
	_panel.add_child(frame)
	_surface = Control.new()
	_surface.position = Vector2(15,41)
	_surface.size = Vector2(270,270)
	_surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	_surface.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_surface.draw.connect(_draw_map)
	_surface.gui_input.connect(_map_input)
	_panel.add_child(_surface)
	_label("CARTOGRAFIA",Rect2(305,38,280,19),13)
	_info = _label("",Rect2(305,59,280,54),11)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label("LEGENDA",Rect2(305,115,280,16),11)
	_legend(Color("#7ed7e5"),"Você",Vector2(305,135))
	_legend(AMBER,"Marcador / base",Vector2(400,135))
	_legend(Color("#9c856a"),"Edificação",Vector2(305,151))
	_legend(Data.UNKNOWN,"Não explorado",Vector2(400,151))
	_marker_info = _label("",Rect2(305,185,280,33),11)
	_marker_info.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_legend(Color("#3e4446"),"Rua",Vector2(305,167))
	_legend(Color("#53634b"),"Terreno",Vector2(400,167))
	_notice = _label("",Rect2(305,220,280,17),9,AMBER)
	_button("−",Rect2(305,242,31,24),_zoom.bind(-1))
	_zoom_info = _label("",Rect2(342,242,35,24),12)
	_button("+",Rect2(380,242,31,24),_zoom.bind(1))
	_button("CENTRALIZAR",Rect2(422,242,165,24),_center_player)
	_button("←",Rect2(305,272,31,24),_pan.bind(Vector2(-1,0)))
	_button("↑",Rect2(340,272,31,24),_pan.bind(Vector2(0,-1)))
	_button("↓",Rect2(375,272,31,24),_pan.bind(Vector2(0,1)))
	_button("→",Rect2(410,272,31,24),_pan.bind(Vector2(1,0)))
	_clear_button = _button("REMOVER MARCADOR",Rect2(445,272,142,24),_clear_marker)
	_overlay.hide()
	_layout()
	reset(_game.map_position_view().get("pixel",Vector2.ZERO))

func _style(color: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.border_color = Color("#8e7d5b")
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 3
	box.content_margin_right = 3
	return box

func _label(value: String, rect: Rect2, size_px: int, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label

func _button(value: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(callback)
	_panel.add_child(button)
	return button

func _legend(color: Color, value: String, at: Vector2) -> void:
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.position = at+Vector2(0,3)
	swatch.size = Vector2(9,9)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(swatch)
	_label(value,Rect2(at+Vector2(13,0),Vector2(145,15)),9,MUTED)

func _layout() -> void:
	var factor := minf(_overlay.size.x/640.0,_overlay.size.y/360.0)
	_panel.scale = Vector2.ONE*factor
	_panel.position = (_overlay.size-Vector2(600,324)*factor)*0.5

func visited_count() -> int:
	return _data.visited_count()

func track(pixel: Vector2) -> void:
	_data.track(pixel)

func reset(pixel: Vector2) -> void:
	_data.reset(pixel)
	_zoom_index = 2
	_chart_revision = -1

func is_open() -> bool:
	return _owns_pause and _overlay.visible

func open() -> bool:
	if _owns_pause or get_tree().paused or not _game.map_can_open():
		return false
	var view: Dictionary = _game.map_position_view()
	if view.is_empty():
		return false
	_player = view.pixel
	_floor = view.floor
	_base = view.get("base")
	_data.track(_player)
	_owns_pause = true
	get_tree().paused = true
	_overlay.show()
	_notice.text = "Clique em uma área explorada para marcar."
	_center_player()
	_close_button.grab_focus()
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
	if _owns_pause and event.physical_keycode in [KEY_F4,KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()
	elif event.physical_keycode == KEY_F4 and open():
		get_viewport().set_input_as_handled()

func _span() -> float:
	return float(Terrain.MAX_PIXEL-Terrain.MIN_PIXEL)/ZOOMS[_zoom_index]

func _center_player() -> void:
	_origin = Data.clamp_origin(_player-Vector2.ONE*_span()/2,_span())
	_refresh()

func _zoom(step: int) -> void:
	var center := _origin+Vector2.ONE*_span()/2
	_zoom_index = clampi(_zoom_index+step,0,ZOOMS.size()-1)
	_origin = Data.clamp_origin(center-Vector2.ONE*_span()/2,_span())
	_refresh()

func _pan(direction: Vector2) -> void:
	_origin = Data.clamp_origin(_origin+direction*_span()/4,_span())
	_refresh()

func _clear_marker() -> void:
	_data.clear_waypoint()
	_notice.text = "Marcador removido."
	_refresh()

func _map_input(event: InputEvent) -> void:
	if not is_open() or not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom(1)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom(-1)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		var pixel := Data.surface_to_world(event.position,_origin,_span(),_surface.size)
		_notice.text = "Marcador definido." if _data.set_waypoint(pixel) else "Área não explorada."
		_refresh()
	else:
		return
	_surface.accept_event()

func _refresh() -> void:
	if _chart_revision != _data.revision:
		_texture = ImageTexture.create_from_image(_data.chart())
		_chart_revision = _data.revision
	var chunk := Terrain.chunk_at(_player)
	_info.text = "Região: %d, %d  |  %s\nÁreas exploradas: %d / 64\nMapa da sessão • sem rastrear inimigos" % [chunk.x,chunk.y,"Térreo" if _floor == 0 else "Pavimento superior",_data.visited_count()]
	_zoom_info.text = "%d×" % ZOOMS[_zoom_index]
	_clear_button.disabled = _data.waypoint == null
	if _data.waypoint == null:
		_marker_info.text = "Nenhum marcador de destino."
	else:
		var target: Vector2 = _data.waypoint
		var delta := target-_player
		var target_chunk := Terrain.chunk_at(target)
		_marker_info.text = "Destino: região %d, %d\nDistância: %.1f células em linha reta" % [target_chunk.x,target_chunk.y,delta.length()/Terrain.TILE_SIZE]
	_surface.queue_redraw()

func _draw_map() -> void:
	if _texture == null:
		return
	var extent := _surface.size
	var rect := Rect2(Vector2.ZERO,extent)
	var source := Rect2((_origin-Vector2.ONE*Terrain.MIN_PIXEL)/Data.SAMPLE,Vector2.ONE*_span()/Data.SAMPLE)
	_surface.draw_texture_rect_region(_texture,rect,source)
	for i in range(Terrain.MIN_CHUNK,Terrain.MAX_CHUNK+2):
		var edge := float(i*Terrain.CHUNK_SIZE)
		var p := Data.world_to_surface(Vector2(edge,edge),_origin,_span(),extent)
		if p.x > 0 and p.x < extent.x:
			_surface.draw_line(Vector2(p.x,0),Vector2(p.x,extent.y),Color("#3a413d"),0.6)
		if p.y > 0 and p.y < extent.y:
			_surface.draw_line(Vector2(0,p.y),Vector2(extent.x,p.y),Color("#3a413d"),0.6)
	if _base != null and _data.known(_base):
		_draw_pin(_base,AMBER,false)
	if _data.waypoint != null:
		_draw_pin(_data.waypoint,AMBER,true)
	_draw_pin(_player,BLUE,true)
	_surface.draw_string(ThemeDB.fallback_font,Vector2(5,14),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)
	_surface.draw_line(Vector2(21,15),Vector2(21,5),INK,1)
	_surface.draw_line(Vector2(21,5),Vector2(18,8),INK,1)
	_surface.draw_line(Vector2(21,5),Vector2(24,8),INK,1)

func _draw_pin(pixel: Vector2, color: Color, round_pin: bool) -> void:
	var p := Data.world_to_surface(pixel,_origin,_span(),_surface.size)
	# Only visible world positions are rendered; a near-edge pin is kept inside the map.
	if not Rect2(Vector2.ZERO,_surface.size).has_point(p):
		return
	p = p.clamp(Vector2(5,5),_surface.size-Vector2(5,5))
	if round_pin:
		_surface.draw_circle(p,4.5,Color("#171918"))
		_surface.draw_circle(p,3.0,color)
	else:
		_surface.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),Color("#171918"))
		_surface.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),color,false,1.5)
