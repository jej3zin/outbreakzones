extends Node2D
## Presentation-only cursor: neutral outline for terrain, HP bar for structures.
const Placement = preload("res://shelter/placement.gd")
const Construction = preload("res://shelter/construction.gd")
var _row: Dictionary = {}
var _allowed: bool = false
var _cell := Vector3i(0,0,-1)

func show_cell(cell: Vector3i, row: Dictionary, active: bool) -> void:
	visible = active
	if not active:
		return
	if cell == _cell and row == _row:
		return
	_cell = cell
	_row = row.duplicate()
	_allowed = Placement.allowed_cell(cell)
	position = Vector2(Placement.center(cell))
	queue_redraw()

func _draw() -> void:
	var color := Color("#b6c6cc") if _allowed else Color("#d17869")
	if not _row.is_empty():
		color = Color("#81bdd2") if _row.get("reinforced",false) else Color("#e3c67c")
	draw_rect(Rect2(-16,-16,32,32),color,false,1.0)
	if _row.is_empty():
		return
	var max_hp: int = Construction.MAX_HP[_row["kind"]]
	var ratio: float = clampf(float(_row["hp"])/max_hp,0.0,1.0)
	draw_rect(Rect2(-16,-21,32,3),Color("#322c2c"))
	draw_rect(Rect2(-16,-21,32*ratio,3),Color("#87b583") if ratio > 0.5 else Color("#d17869"))
