extends SceneTree
const Inventory = preload("res://survival/inventory.gd")
const Catalog = preload("res://survival/item_catalog.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	var a = Inventory.new()
	var b = Inventory.new()
	check(not a.apply({"water": 1}) and a.snapshot().is_empty(), "unconfigured rejected")
	check(not a.configure(0, 1000) and not a.configure(1000.0, 1000), "invalid capacity rejected")
	check(a.configure(2000, 2500) and b.configure(1000, 1000), "configure independent capacities")
	check(not a.configure(2000, 2500), "policy immutable")
	var spec: Dictionary = Catalog.definition("water")
	spec["mass_g"] = 0
	check(Catalog.definition("water")["mass_g"] == 500, "catalog view isolated")
	check(a.apply({"water": 2, "food": 2}), "initial fixture")
	check(a.usage() == Vector2i(1600, 1900), "exact integer accounting")
	var before: Dictionary = a.snapshot()
	for bad in [{}, {"unknown": 1}, {"water": 0}, {"water": 1.0}, {"water": true}, {"water": -3}, {"water": 1001}, {"water": -9223372036854775807}, {1: 1}, {"water": 1, "food": -1, "wood": 1}]:
		check(not a.apply(bad) and a.snapshot() == before, "invalid transaction atomic")
	check(a.apply({"water": -1, "wood": 0}) == false and a.snapshot() == before, "zero operation rejected")
	check(a.apply({"food": -1, "water": 1}), "net capacity checked")
	check(a.quantity("water") == 3 and a.quantity("food") == 1, "batch counts")
	check(a.transfer_to(b, "water", 1), "transfer")
	check(a.quantity("water") == 2 and b.quantity("water") == 1, "conservation")
	before = a.snapshot()
	var dest_before: Dictionary = b.snapshot()
	check(not a.transfer_to(b, "water", 1), "volume overflow at destination")
	check(a.snapshot() == before and b.snapshot() == dest_before, "two-sided failure atomic")
	check(not a.transfer_to(a, "water", 1) and not a.transfer_to(null, "water", 1), "invalid destination")
	check(not a.transfer_to(b, "water", -1) and not a.transfer_to(b, "water", 1.0), "invalid transfer quantity")
	check(b.transfer_to(a, "water", 1) and b.quantity("water") == 0, "reverse transfer")
	check(b.snapshot()["counts"].is_empty(), "zero count removed")
	var saved: Dictionary = a.snapshot()
	var restored = Inventory.new()
	restored.configure(2000, 2500)
	check(restored.restore(saved) and restored.snapshot() == saved, "roundtrip")
	var alias: Dictionary = restored.snapshot()
	alias["counts"]["water"] = 99
	check(restored.snapshot() == saved, "snapshot cannot mutate authority")
	var bad_restore: Dictionary = saved.duplicate(true)
	bad_restore["schema"] = 2
	check(not restored.restore(bad_restore) and restored.snapshot() == saved, "future schema rejected")
	for invalid in [{"water": 0}, {"water": -1}, {"water": 100}, {"water": 1.0}, {"unknown": 1}, {"wood": 3}, {1: 1}]:
		bad_restore = saved.duplicate(true)
		bad_restore["counts"] = invalid
		check(not restored.restore(bad_restore) and restored.snapshot() == saved, "invalid restore atomic")
	bad_restore = saved.duplicate(true)
	bad_restore["mass_limit_g"] = 9999
	check(not restored.restore(bad_restore), "capacity mismatch rejected")
	bad_restore = saved.duplicate(true)
	bad_restore["extra"] = 1
	check(not restored.restore(bad_restore), "extra field rejected")
	var copy: Dictionary = saved.duplicate(true)
	check(restored.restore(copy), "restore fresh input")
	copy["counts"].clear()
	check(restored.snapshot() == saved, "restore alias isolated")
	# Repeated valid transfers preserve counts across both containers.
	var left = Inventory.new()
	var right = Inventory.new()
	left.configure(100000, 100000)
	right.configure(100000, 100000)
	check(left.apply({"cloth": 50}), "per-item quantity boundary")
	check(not left.apply({"cloth": 1}), "per-item overflow rejected")
	for i in range(50):
		check(left.transfer_to(right, "cloth", 1), "bounded transfer forward")
		check(left.quantity("cloth") + right.quantity("cloth") == 50, "conservation forward")
	for i in range(50):
		check(right.transfer_to(left, "cloth", 1), "bounded transfer reverse")
		check(left.quantity("cloth") + right.quantity("cloth") == 50, "conservation reverse")
	check(left.quantity("cloth") == 50 and right.snapshot()["counts"].is_empty(), "roundtrip conservation")
	print("OZ_SURVIVAL_INVENTORY_TESTS: %d checks, %d failures" % [_checks, _failures])
	if _failures == 0:
		print("OZ_SURVIVAL_INVENTORY_PASS")
	quit(0 if _failures == 0 else 1)
