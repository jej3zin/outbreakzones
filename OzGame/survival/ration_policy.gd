extends RefCounted
## C02c R3 provisional reserve: one water and one food unit per source.
## All food species share one reserve; the oldest usable lot is eaten first.
const Foods = preload("res://survival/food_catalog.gd")
const MIN_RESERVE: int = 1

static func can_take(stock: Dictionary,item: String) -> bool:
	var counts: Dictionary = stock.get("counts",{})
	if counts.get(item,0) <= 0:
		return false
	if item == "water":
		return counts[item] > MIN_RESERVE
	if not Foods.RELIEF.has(item):
		return false
	var total: int = 0
	for food in Foods.RELIEF:
		total += int(counts.get(food,0))
	return total > MIN_RESERVE

static func select(stock: Dictionary,category: String) -> String:
	if category == "water":
		return "water" if can_take(stock,"water") else ""
	if category != "food":
		return ""
	var food := Foods.earliest(stock.get("freshness",{}))
	if food.is_empty():
		food = "food"
	return food if can_take(stock,food) else ""
