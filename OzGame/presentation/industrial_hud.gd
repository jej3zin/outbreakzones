extends Control
## Read-only presentation at the existing 640x360 logical viewport.
## No input, simulation, save schema or inventory mutation.
const INK := Color("#e8ddc5")
const EDGE := Color("#827767")
const BACK := Color(0.075, 0.08, 0.08, 0.92)
const TRACK := Color("#494846")
const RED := Color("#c8433e")
const AMBER := Color("#d8a753")
const BLUE := Color("#6cc4de")
const OLIVE := Color("#a4b86c")
const PINK := Color("#d77788")
const UNIT := 108000.0
const ICONS := {
	"health": ["..##..","..##..","######","######","..##..","..##.."],
	"food": ["#.#.##","#.#.##","###.##",".#..##",".#...#",".#...#"],
	"water": ["..#...","..##..",".###..",".####.","######",".####."],
	"energy": ["...##.","..##..",".####.","..##..",".##...","##...."],
	"stamina": ["..##..","..##..",".###..","##.###","..##..",".#..##"],
	"sanity": [".####.","##.#.#","##.###","###.##",".#.##.","..##.."],
	"bandage": ["...##.","..####",".##.##","##.##.","####..",".##..."],
	"fist": [".####.","######","######","######",".####.",".####."],
	"melee": ["....##","...##.","..##..",".##...","###...","##...."],
	"firearm": ["######","######","###...",".##...",".##...",".##..."],
	"calendar": ["#...#.","######","#....#","######","#....#","######"],
	"weather": ["#.#.#.",".###..","######",".###..","#.#.#.","..#..."],
	"meal": [".####.","######","#....#","#....#","######",".####."],
}
var _view: Dictionary = {}
var _notice := ""
var _notice_until := 0
var _persistent_notice := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

static func percent(raw: Variant) -> int:
	return clampi(int(float(raw) * 100.0 / UNIT), 0, 100)

# Snapshot taken from the same authoritative status_view as the legacy panel.
static func compose(date: String, hour: String, weather: String, temperature: int,
		health: int, status: Dictionary, food_ids: Array, sleeping: bool, dead: bool, equipped: Dictionary = {}) -> Dictionary:
	var needs: Dictionary = status.get("needs", {})
	var injuries: Dictionary = status.get("injuries", {})
	var exposure: Dictionary = status.get("exposure", {})
	var counts: Dictionary = status.get("pack", {}).get("counts", {})
	var food: int = int(counts.get("food", 0))
	for id in food_ids:
		food += int(counts.get(id, 0))
	return {
		"date": date, "hour": hour, "weather": weather, "temperature": temperature,
		"health": clampi(health, 0, 100), "bleeding": int(injuries.get("bleeding", 0)),
		"needs": [percent(needs.get("hunger", 0)), percent(needs.get("thirst", 0)),
			percent(needs.get("energy", 0)), percent(needs.get("stamina", 0)), percent(exposure.get("sanity", 0))],
		"counts": [food, int(counts.get("water", 0)), int(counts.get("bandage", 0))],
		"sleeping": sleeping, "dead": dead,
		# Current combat exposes no equipped item/ammo/durability data.
		"weapon": weapon_view(equipped)
	}

# Explicit future presentation contract. Never infer ammunition from weapon type.
# Missing or invalid data falls back to the truthful current combat state.
static func weapon_view(equipped: Dictionary) -> Dictionary:
	var kind: Variant = equipped.get("kind")
	var durability: Variant = equipped.get("durability")
	if kind not in ["melee","firearm"] or typeof(durability) != TYPE_INT or durability < 0 or durability > 100:
		return {"kind":"unarmed"}
	if kind == "melee":
		return {"kind":"melee","durability":durability}
	var loaded: Variant = equipped.get("loaded")
	var reserve: Variant = equipped.get("reserve")
	if typeof(loaded) != TYPE_INT or typeof(reserve) != TYPE_INT or loaded < 0 or reserve < 0:
		return {"kind":"unarmed"}
	return {"kind":"firearm","durability":durability,"loaded":loaded,"reserve":reserve}

func present(view: Dictionary) -> void:
	if _view != view:
		_view = view.duplicate(true)
		queue_redraw()

func presentation_snapshot() -> Dictionary:
	return _view.duplicate(true)

func present_notice(message: String, persistent: bool = false) -> void:
	if message == _notice and persistent == _persistent_notice:
		return
	_notice = message
	_persistent_notice = persistent
	_notice_until = Time.get_ticks_msec() + 4000
	queue_redraw()

func _process(_delta: float) -> void:
	if not _persistent_notice and not _notice.is_empty() and Time.get_ticks_msec() >= _notice_until:
		_notice = ""
		queue_redraw()

func _panel(r: Rect2) -> void:
	var p := r.position
	var q := r.end
	var cut := 3.0
	var points := PackedVector2Array([p + Vector2(cut,0), Vector2(q.x-cut,p.y),
		Vector2(q.x,p.y+cut), q-Vector2(0,cut), q-Vector2(cut,0),
		Vector2(p.x+cut,q.y), Vector2(p.x,q.y-cut), p+Vector2(0,cut)])
	draw_colored_polygon(points, BACK)
	points.append(points[0])
	draw_polyline(points, EDGE, 1.0)

func _text(at: Vector2, value: String, size_px: int = 9, tint: Color = INK, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, width, size_px, tint)

func _center(at: Vector2, value: String, size_px: int = 9, tint: Color = INK) -> void:
	var w := ThemeDB.fallback_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_text(at - Vector2(w/2.0, 0), value, size_px, tint)

func _icon(at: Vector2, name: String, tint: Color, pixel: int = 1) -> void:
	var rows: Array = ICONS[name]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(at + Vector2(x,y)*pixel, Vector2.ONE*pixel), tint)

func _bar(at: Vector2, width: float, ratio: float, tint: Color) -> void:
	draw_rect(Rect2(at, Vector2(width,3)), TRACK)
	draw_rect(Rect2(at, Vector2(width*clampf(ratio,0.0,1.0),3)), tint)

func _draw() -> void:
	if _view.is_empty():
		return
	var w := size.x
	var h := size.y
	var center_x := w/2.0
	# Top center, including fictional year and neutral day, not Gregorian.
	var date_line: String = "%s • %s" % [_view["date"],_view["hour"]]
	var weather_line: String = "%d °C • %s" % [_view["temperature"],_view["weather"]]
	var date_width := ThemeDB.fallback_font.get_string_size(date_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var weather_width := ThemeDB.fallback_font.get_string_size(weather_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var top_width := maxf(100, maxf(date_width,weather_width)+24)
	_panel(Rect2(center_x-top_width/2.0,5,top_width,29))
	_icon(Vector2(center_x-(date_width+10)/2.0,8),"calendar",RED)
	_text(Vector2(center_x-(date_width+10)/2.0+10,16),date_line,10)
	_icon(Vector2(center_x-(weather_width+10)/2.0,20),"weather",AMBER)
	_text(Vector2(center_x-(weather_width+10)/2.0+10,27),weather_line,9,INK)

	var y := h-48
	_panel(Rect2(6,y,211,42))
	_icon(Vector2(12,y+6),"health",RED,2)
	_text(Vector2(28,y+14),"%d/100" % _view["health"],10)
	_bar(Vector2(28,y+18),90,float(_view["health"])/100.0,RED)
	if _view["bleeding"]>0:
		_icon(Vector2(126,y+8),"water",RED)
		_text(Vector2(135,y+14),"Sangramento",9,RED)
	draw_line(Vector2(12,y+25),Vector2(211,y+25),EDGE,0.7)
	var names := ["food","water","energy","stamina","sanity"]
	var colors := [AMBER,BLUE,AMBER,BLUE,PINK]
	for i in 5:
		var x := 12.0 + i*39.5
		_icon(Vector2(x,y+30),names[i],colors[i])
		_text(Vector2(x+10,y+37),"%d%%" % _view["needs"][i],9)

	var slots := ["meal","water","bandage"]
	var slot_colors := [AMBER,BLUE,INK]
	for i in 3:
		var x := center_x - 47 + i*32
		var sy := h-39
		_panel(Rect2(x,sy,30,33))
		_text(Vector2(x+3,sy+9),str(i+1),8)
		_icon(Vector2(x+9,sy+10),slots[i],slot_colors[i],2)
		_text(Vector2(x+3,sy+29),str(_view["counts"][i]),9)

	_panel(Rect2(w-110,h-32,104,26))
	var weapon: Dictionary = _view["weapon"]
	if weapon["kind"] == "unarmed":
		_icon(Vector2(w-103,h-25),"fist",INK,2)
		_text(Vector2(w-86,h-16),"Desarmado",10)
	else:
		_icon(Vector2(w-103,h-25),weapon["kind"],INK,2)
		var description: String = "%d/%d" % [weapon["loaded"],weapon["reserve"]] if weapon["kind"] == "firearm" else "Arma branca"
		_text(Vector2(w-86,h-21),description,9,INK,76)
		_bar(Vector2(w-86,h-14),47,float(weapon["durability"])/100.0,OLIVE)
		_text(Vector2(w-35,h-9),"%d%%" % weapon["durability"],8)
	if _view["dead"]:
		_center(Vector2(center_x,h/2.0),"Você morreu • F9 carregar",15,RED)
	elif _view["sleeping"]:
		_center(Vector2(center_x,h-49),"Dormindo • H acordar",10)
	if not _notice.is_empty():
		# Restrict notice to a single clipped line; full detail remains in F1.
		_panel(Rect2(center_x-150,h-70,300,17))
		_text(Vector2(center_x-144,h-58),_notice,9,INK,288)
