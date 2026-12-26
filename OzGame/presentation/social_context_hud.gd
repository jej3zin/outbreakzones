extends Control
## Keyboard-driven live context panels. Read-only, mouse-transparent; never pause or issue commands.
const INK := Color("#f0dfb9")
const MUTED := Color("#b3a58d")
const EDGE := Color("#827767")
const BACK := Color(0.075,0.08,0.08,0.96)
const AMBER := Color("#d8a753")
const GREEN := Color("#a4b86c")
const RED := Color("#c8433e")
const BLUE := Color("#6cc4de")
var _view: Dictionary = {}
var _font := FontVariation.new()

func _ready() -> void:
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.30
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	hide()

func present(view: Dictionary) -> void:
	if _view != view:
		_view = view.duplicate(true)
		queue_redraw()
	visible = not view.is_empty()

func presentation_snapshot() -> Dictionary:
	return _view.duplicate(true)

func _panel(rect: Rect2) -> void:
	var p := rect.position
	var q := rect.end
	var points := PackedVector2Array([p+Vector2(3,0),Vector2(q.x-3,p.y),Vector2(q.x,p.y+3),q-Vector2(0,3),q-Vector2(3,0),Vector2(p.x+3,q.y),Vector2(p.x,q.y-3),p+Vector2(0,3)])
	draw_colored_polygon(points,BACK)
	points.append(points[0])
	draw_polyline(points,EDGE,1.0)

func _width(text: String,font_size: int) -> float:
	return _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x

func _text(at: Vector2,text: String,font_size: int,color: Color,width: float) -> void:
	draw_string(_font,at.round(),text,HORIZONTAL_ALIGNMENT_LEFT,width,font_size,color)

func _wrap(text: String,width: float,font_size: int) -> PackedStringArray:
	var result := PackedStringArray()
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ",false):
			var candidate := word if line.is_empty() else line+" "+word
			if not line.is_empty() and _width(candidate,font_size)>width:
				result.append(line)
				line = word
			else:
				line = candidate
			# Long unbroken strings must not bleed across the panel.
			if _width(line,font_size)>width:
				while not line.is_empty() and _width(line+"…",font_size)>width:
					line = line.left(-1)
				line += "…"
		result.append(line)
	return result

func _cut(text: String,width: float,font_size: int) -> String:
	if _width(text,font_size)<=width:
		return text
	while not text.is_empty() and _width(text+"…",font_size)>width:
		text = text.left(-1)
	return text+"…"

func _header(rect: Rect2,title: String,hint: String) -> void:
	_panel(rect)
	_text(rect.position+Vector2(8,15),title,13,INK,rect.size.x-16)
	_text(rect.position+Vector2(8,28),hint,9,MUTED,rect.size.x-16)
	draw_line(rect.position+Vector2(8,33),rect.position+Vector2(rect.size.x-8,33),EDGE,0.7)

func _sections(rect: Rect2,groups: Array) -> void:
	# Adapt text size to fit all cards when possible; F1 preserves full legacy diagnostics.
	var font_size := 10
	var available := rect.size.y-42
	var width := rect.size.x-16
	var used := 0
	while font_size>=8:
		used = 0
		for group in groups:
			used += 17
			for row in group.rows:
				used += _wrap(str(row),width,font_size).size()*(font_size+3)
		if used<=available or font_size==8:
			break
		font_size -= 1
	var y := rect.position.y+45
	for group in groups:
		if y>rect.end.y-8:
			break
		_text(Vector2(rect.position.x+8,y),str(group.title),10,AMBER,width)
		y += 13
		for row in group.rows:
			for line in _wrap(str(row),width,font_size):
				if y>rect.end.y-9:
					_text(Vector2(rect.position.x+8,rect.end.y-4),"F1 • detalhe completo",8,MUTED,width)
					return
				_text(Vector2(rect.position.x+8,y),line,font_size,INK,width)
				y += font_size+3
		y += 4

func _notice(text: String,color: Color) -> void:
	if text.is_empty():
		return
	var rect := Rect2(6,size.y-43,size.x-12,37)
	_panel(rect)
	var lines := _wrap(text,rect.size.x-16,10)
	for i in mini(2,lines.size()):
		var line := lines[i]
		if i==1 and lines.size()>2:
			line = _cut(line+"…",rect.size.x-16,10)
		_text(rect.position+Vector2(8,14+i*13),line,10,color,rect.size.x-16)

func _health(at: Vector2,health: int,width: float) -> void:
	_text(at,"Vida %d/100" % health,10,INK,width)
	draw_rect(Rect2(at+Vector2(0,4),Vector2(width,3)),Color("#45433f"))
	draw_rect(Rect2(at+Vector2(0,4),Vector2(width*clampf(health/100.0,0,1),3)),RED if health<=50 else GREEN)

func _draw() -> void:
	if _view.is_empty():
		return
	match _view.mode:
		"community":
			var w := minf(232.0,(size.x-150)/2.0)
			var h := size.y-56
			var left := Rect2(6,6,w,h)
			var right := Rect2(size.x-w-6,6,w,h)
			_header(left,"COMUNIDADE","F6 fechar • B ocupar/criar • F1 DEV")
			_sections(left,_view.left)
			_header(right,"TRABALHO COMUNITÁRIO","F7 selecionar • F8 vincular • Del desvincular")
			_sections(right,_view.right)
			_notice(_view.get("notice",""),_view.get("notice_color",AMBER))
		"group":
			var rect := Rect2(6,6,minf(303,size.x-12),minf(254,size.y-54))
			_header(rect,"GRUPO  %d/%d" % [_view.members.size(),_view.limit],"F2 fechar • líder: você")
			_text(rect.position+Vector2(8,45),"2 Seguir   3 Aguardar   4 Base   6 Reagrupar",10,AMBER,rect.size.x-16)
			if _view.members.is_empty():
				_text(rect.position+Vector2(8,68),"Nenhum acompanhante.",11,MUTED,rect.size.x-16)
			for i in _view.members.size():
				var member: Dictionary = _view.members[i]
				var y: float = rect.position.y+55+i*47
				var card := Rect2(rect.position.x+6,y,rect.size.x-12,44)
				draw_rect(card,Color("#232622"))
				draw_rect(Rect2(card.position,Vector2(3,card.size.y)),BLUE if not member.separated else AMBER)
				_text(card.position+Vector2(7,12),"Civil #%d" % member.id,11,INK,90)
				_health(card.position+Vector2(100,11),member.health,84)
				var care: String = str(member.care)
				if member.bleeding>0:
					care += (" • " if not care.is_empty() else "")+"S%d"%member.bleeding
				_text(card.position+Vector2(190,12),care,9,AMBER,card.size.x-194)
				_text(card.position+Vector2(7,27),_cut(member.status,card.size.x-14,10),10,INK,card.size.x-14)
				_text(card.position+Vector2(7,39),_cut(member.reply,card.size.x-14,9),9,MUTED,card.size.x-14)
			_notice(_view.notice,INK)
		"talk":
			var rect := Rect2(6,6,minf(288,size.x-12),174)
			_header(rect,"CONVERSA • CIVIL #%d" % _view.id,"Tab trocar • E fechar")
			_health(rect.position+Vector2(8,47),_view.health,120)
			_text(rect.position+Vector2(145,48),_view.care,10,AMBER,rect.size.x-153)
			_text(rect.position+Vector2(8,67),_cut(_view.status,rect.size.x-16,11),11,INK,rect.size.x-16)
			var y := rect.position.y+77
			for action in _view.actions:
				draw_rect(Rect2(rect.position.x+8,y,rect.size.x-16,17),Color("#272924"))
				_text(Vector2(rect.position.x+14,y+12),str(action),10,AMBER,rect.size.x-28)
				y += 20
			_notice(_view.notice,INK)
