extends Node2D
## Detached non-colliding ground projection. Redraw only on revision/floor change.
const Placement = preload("res://shelter/placement.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
var _rows: Array = []

func sync_view(rows: Array, floor: int) -> bool:
	if floor not in [0,1] or rows.size() > Farm.MAX_PLOTS:
		return false
	var seen: Dictionary = {}
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or typeof(row.get("cell")) != TYPE_VECTOR3I or seen.has(row["cell"]) or not Placement.allowed_cell(row["cell"]):
			return false
		if typeof(row.get("growth")) != TYPE_INT or row["growth"] < 0 or row["growth"] > Farm.MATURITY or typeof(row.get("moisture")) != TYPE_INT or row["moisture"] < 0 or row["moisture"] > Farm.MAX_MOISTURE:
			return false
		seen[row["cell"]] = true
	_rows = rows.duplicate(true) if floor == 0 else []
	queue_redraw()
	return true

func visible_count() -> int:
	return _rows.size()

func _draw() -> void:
	for row in _rows:
		var center := Vector2(Placement.center(row["cell"]))
		draw_rect(Rect2(center-Vector2(15,15),Vector2(30,30)),Color("#4a392b"))
		for offset in [-9,0,9]:
			draw_rect(Rect2(center+Vector2(-12,offset-2),Vector2(24,4)),Color("#936d4b"))
		var growth: int = row["growth"]
		var foliage := Color("#9ab768") if growth < Farm.MATURITY else Color("#e5c56a")
		if growth > 0:
			for y in [-9,0,9]:
				for x in [-8,0,8]:
					draw_rect(Rect2(center+Vector2(x-growth,y-growth),Vector2.ONE*(growth*2+1)),foliage)
		else:
			for x in [-8,0,8]:
				draw_rect(Rect2(center+Vector2(x,-1),Vector2(2,2)),Color("#c5a57d"))
		for i in range(Farm.MAX_MOISTURE):
			draw_rect(Rect2(center+Vector2(-12+i*6,12),Vector2(5,2)),Color("#6fa5c0") if i < row["moisture"] else Color("#2d2622"))
