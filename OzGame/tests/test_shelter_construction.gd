extends SceneTree
const Construction = preload("res://shelter/construction.gd")
const Inventory = preload("res://survival/inventory.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	var site = Construction.new()
	var bag = Inventory.new()
	var a := Vector3i(1, 1, 0)
	var b := Vector3i(2, 1, 0)
	var c := Vector3i(1, 1, 1)
	var d := Vector3i(3, 1, 0)
	check(bag.configure(100000, 100000), "inventory configured")
	check(bag.apply({"wood": 8, "stone": 2, "scrap": 3}), "fixture")
	var before: Dictionary = bag.snapshot()
	check(not site.build(bag, a, "wall"), "unconfigured rejected")
	check(not site.configure([]) and not site.configure([a, a]) and not site.configure([Vector2i.ZERO]), "invalid cells rejected")
	check(site.configure([a, b, c, d]), "trusted cells configured")
	check(not site.configure([a]), "immutable cell policy")
	for invalid in [Vector3i(9, 9, 0), Vector2i(1, 1), "1,1,0"]:
		check(not site.build(bag, invalid, "wall") and bag.snapshot() == before and site.snapshot().is_empty(), "invalid placement atomic")
	check(not site.build(null, a, "wall") and not site.build(RefCounted.new(), a, "wall"), "foreign inventory rejected")
	check(not site.build(bag, a, "unknown") and bag.snapshot() == before, "unknown recipe rejected")
	var cost: Dictionary = Construction.recipe("barricade")
	cost["wood"] = 0
	check(Construction.recipe("barricade")["wood"] == 2, "recipe detached")
	check(site.build(bag, a, "barricade"), "barricade created")
	check(bag.quantity("wood") == 6 and bag.quantity("scrap") == 2 and bag.quantity("stone") == 2, "exact debit")
	before = bag.snapshot()
	check(not site.build(bag, a, "gate") and bag.snapshot() == before and site.kind_at(a) == "barricade", "duplicate placement atomic")
	check(site.build(bag, b, "wall"), "wall created")
	check(site.build(bag, c, "gate"), "different floor independent")
	check(bag.snapshot()["counts"].is_empty(), "all real materials consumed")
	before = bag.snapshot()
	var state: Dictionary = site.snapshot()
	check(not site.build(bag, d, "wall") and bag.snapshot() == before and site.snapshot() == state, "insufficient resources atomic")
	check(bag.apply({"wood": 3}), "partial materials")
	before = bag.snapshot()
	check(not site.build(bag, d, "wall") and bag.snapshot() == before and site.snapshot() == state, "partial cost rejected without debit")
	var view: Dictionary = site.snapshot()
	view.clear()
	check(site.snapshot() == state and site.kind_at(c) == "gate" and site.kind_at(d).is_empty(), "detached snapshot")
	var bounded = Construction.new()
	var cells: Array = []
	for i in range(513):
		cells.append(Vector3i(i, 0, 0))
	check(bounded.configure(cells), "bounded fixture")
	var supply = Inventory.new()
	check(supply.configure(100000, 100000), "supply")
	for i in range(512):
		check(supply.apply({"wood": 2, "scrap": 1}) and bounded.build(supply, cells[i], "barricade"), "bounded construction")
	check(supply.apply({"wood": 2, "scrap": 1}), "remaining materials")
	before = supply.snapshot()
	check(not bounded.build(supply, cells[512], "barricade") and supply.snapshot() == before and bounded.snapshot().size() == 512, "structure cap atomic")
	print("OZ_SHELTER_CONSTRUCTION_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_SHELTER_CONSTRUCTION_PASS")
	quit(0 if _failures == 0 else 1)
