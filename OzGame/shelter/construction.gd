extends RefCounted
## H01: single-threaded construction authority, no scene or disk integration.
## Allowed cells are supplied once by trusted world adapter; not player input.
const Inventory = preload("res://survival/inventory.gd")
const MAX_CELLS: int = 4096
const MAX_STRUCTURES: int = 512
const RECIPES: Dictionary = {
	"barricade": {"wood": 2, "scrap": 1},
	"wall": {"wood": 3, "stone": 2},
	"gate": {"wood": 3, "scrap": 2}
}
var _configured: bool = false
var _allowed: Dictionary = {}
var _structures: Dictionary = {}

func configure(cells: Array) -> bool:
	if _configured or cells.is_empty() or cells.size() > MAX_CELLS:
		return false
	var candidate: Dictionary = {}
	for cell in cells:
		if typeof(cell) != TYPE_VECTOR3I or candidate.has(cell):
			return false
		candidate[cell] = true
	_allowed = candidate
	_configured = true
	return true

static func recipe(kind: String) -> Dictionary:
	if not RECIPES.has(kind):
		return {}
	return RECIPES[kind].duplicate(true)

func build(inventory: RefCounted, cell: Variant, kind: String) -> bool:
	if not _configured or typeof(cell) != TYPE_VECTOR3I:
		return false
	if not _allowed.has(cell) or _structures.has(cell) or _structures.size() >= MAX_STRUCTURES:
		return false
	if inventory == null or inventory.get_script() != Inventory:
		return false
	var cost: Dictionary = recipe(kind)
	if cost.is_empty():
		return false
	var delta: Dictionary = {}
	for item in cost:
		delta[item] = -int(cost[item])
	# All placement checks precede the only fallible resource mutation.
	# No callbacks or awaits between inventory debit and registry commit.
	if not inventory.apply(delta):
		return false
	_structures[cell] = kind
	return true

func kind_at(cell: Vector3i) -> String:
	return String(_structures.get(cell, ""))

func snapshot() -> Dictionary:
	return _structures.duplicate(true)
