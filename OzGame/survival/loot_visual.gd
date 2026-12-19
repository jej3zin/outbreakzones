extends Node2D
## Visual only. Positions, stock and access originate from the sealed registry.
const Foods = preload("res://survival/food_catalog.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const ICONS = {
	"food":preload("res://assets/survival/food.png"),
	"water":preload("res://assets/survival/water.png"),
	"bandage":preload("res://assets/survival/bandage.png"),
	"cloth":preload("res://assets/survival/cloth.png"),
	"wood":preload("res://assets/survival/wood.png"),
	"stone":preload("res://assets/survival/stone.png"),
	"scrap":preload("res://assets/survival/scrap.png")
}
var _items: Array[String] = []
var _accessible: bool = false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func apply_view(row: Dictionary) -> void:
	position = Vector2(row["pixel"])
	var items: Array[String] = []
	var counts: Dictionary = row["counts"]
	for id in ICONS:
		if counts.get(id,0) > 0:
			items.append(id)
	for item in Crops.SEED_IDS+Foods.IDS:
		if counts.get(item,0) > 0:
			items.append(item)
	var accessible: bool = row["accessible"]
	if items != _items or accessible != _accessible:
		_items = items
		_accessible = accessible
		queue_redraw()

func visible_items() -> Array[String]:
	return _items.duplicate()

func _draw() -> void:
	if _items.is_empty():
		return
	draw_circle(Vector2.ZERO,10.0,Color(0.05,0.05,0.05,0.45))
	draw_arc(Vector2.ZERO,10.0,0.0,TAU,24,Color("#e9d18a") if _accessible else Color("#b2b6af"),1.5,true)
	# Each icon is 16 world pixels; stagger in three columns around the
	# authoritative ground anchor. No collision or click interception.
	for i in range(_items.size()):
		@warning_ignore("integer_division")
		var row: int = i / 3
		var column: int = i % 3
		var count: int = mini(3,_items.size()-row*3)
		var x: float = (float(column)-(float(count)-1.0)/2.0)*11.0
		var offset := Vector2(x,-10.0-float(row)*14.0)
		if _items[i] in Crops.SEED_IDS:
			_draw_seed_packet(offset,_items[i])
		elif _items[i] in Foods.IDS:
			_draw_food(offset,_items[i])
		else:
			draw_texture_rect(ICONS[_items[i]],Rect2(offset-Vector2(8,8),Vector2(16,16)),false)
	if _accessible:
		draw_rect(Rect2(-7,10,14,12),Color(0.08,0.09,0.10,0.92))
		draw_string(ThemeDB.fallback_font,Vector2(-4,20),"G",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#f5e4a8"))

func _draw_seed_packet(offset: Vector2, seed_id: String) -> void:
	draw_rect(Rect2(offset-Vector2(6,7),Vector2(12,14)),Color("#61513b"))
	draw_rect(Rect2(offset-Vector2(5,6),Vector2(10,12)),Color("#c5af79"))
	draw_rect(Rect2(offset-Vector2(5,6),Vector2(10,2)),Color("#d97d42") if seed_id == "seed_carrot" else Color("#e4c34b") if seed_id == "seed_corn" else Color("#71915b"))
	for point in [Vector2(-3,-1),Vector2(1,1),Vector2(-1,3)]:
		draw_rect(Rect2(offset+point,Vector2(2,2)),Color("#705033"))

func _draw_food(offset: Vector2,item: String) -> void:
	match item:
		"food_fresh":
			draw_rect(Rect2(offset+Vector2(-5,-4),Vector2(10,8)),Color("#597b44"))
			draw_rect(Rect2(offset+Vector2(-3,-6),Vector2(6,12)),Color("#83a653"))
			draw_rect(Rect2(offset+Vector2(-1,-4),Vector2(2,8)),Color("#c4c377"))
		"food_carrot":
			draw_rect(Rect2(offset+Vector2(-3,-6),Vector2(6,3)),Color("#61914a"))
			draw_rect(Rect2(offset+Vector2(-3,-3),Vector2(6,5)),Color("#e78a42"))
			draw_rect(Rect2(offset+Vector2(-2,2),Vector2(4,3)),Color("#bd6335"))
			draw_rect(Rect2(offset+Vector2(-1,5),Vector2(2,2)),Color("#bd6335"))
		"food_corn":
			draw_rect(Rect2(offset+Vector2(-4,-6),Vector2(8,12)),Color("#638b45"))
			draw_rect(Rect2(offset+Vector2(-3,-6),Vector2(6,9)),Color("#efcf5c"))
			for y in [-4,-1,2]:
				draw_rect(Rect2(offset+Vector2(-3,y),Vector2(6,1)),Color("#af8a3f"))
		"food_dried":
			draw_rect(Rect2(offset-Vector2(6,5),Vector2(12,10)),Color("#75533b"))
			draw_rect(Rect2(offset-Vector2(5,4),Vector2(10,8)),Color("#bc9261"))
			draw_rect(Rect2(offset+Vector2(-4,-1),Vector2(8,2)),Color("#805733"))
