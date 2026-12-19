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
# Provisional DEV balance; no real-time clock or automatic repair here.
const MAX_HP: Dictionary = {"barricade": 100, "wall": 200, "gate": 150}
const REPAIR_ITEM: Dictionary = {"barricade": "wood", "wall": "stone", "gate": "scrap"}
const REPAIR_HP: int = 25
# One optional reinforcement per structure; provisional DEV recipes.
const REINFORCE_COST: Dictionary = {
	"barricade": {"scrap": 2},
	"wall": {"stone": 2,"scrap": 1},
	"gate": {"wood": 1,"scrap": 2}
}
const DAILY_WEAR: int = 2
const MAX_ELAPSED_DAYS: int = 365
var _health: Dictionary = {}
var _reinforced: Dictionary = {}
var _geometry_revision: int = 0
var _open_gates: Dictionary = {}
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
	_health[cell] = MAX_HP[kind]
	_geometry_revision += 1
	return true

func kind_at(cell: Vector3i) -> String:
	return String(_structures.get(cell, ""))

func snapshot() -> Dictionary:
	return _structures.duplicate(true)

func health_at(cell: Vector3i) -> int:
	return int(_health.get(cell,0))

# Trusted simulation command, never directly exposed as player input.
func damage(cell: Variant, amount: Variant) -> bool:
	if typeof(cell) != TYPE_VECTOR3I or not _structures.has(cell):
		return false
	if typeof(amount) != TYPE_INT or amount <= 0 or amount > 1000:
		return false
	var effective: int = int(amount)
	if _reinforced.has(cell):
		# Round up so even a weak successful hit always causes damage.
		@warning_ignore("integer_division")
		effective = (effective*3+3)/4
	return _apply_damage(cell,effective)

func _apply_damage(cell: Vector3i, amount: int) -> bool:
	var remaining: int = maxi(0,health_at(cell)-amount)
	if remaining == 0:
		_structures.erase(cell)
		_health.erase(cell)
		_open_gates.erase(cell)
		_reinforced.erase(cell)
		_geometry_revision += 1
	else:
		_health[cell] = remaining
	return true

# The future scheduler must call once per elapsed game day, not per frame.
# No implicit clock authority and no resources returned on destruction.
func wear_days(days: Variant) -> bool:
	if not _configured or typeof(days) != TYPE_INT or days <= 0 or days > MAX_ELAPSED_DAYS:
		return false
	for cell in _structures.keys():
		wear_structure(cell,int(days)*DAILY_WEAR)
	return true

func repair(inventory: RefCounted, cell: Variant) -> bool:
	if typeof(cell) != TYPE_VECTOR3I or not _structures.has(cell):
		return false
	if inventory == null or inventory.get_script() != Inventory:
		return false
	var kind: String = _structures[cell]
	var current: int = health_at(cell)
	var maximum: int = MAX_HP[kind]
	if current >= maximum:
		return false
	var delta: Dictionary = {}
	delta[REPAIR_ITEM[kind]] = -1
	if not inventory.apply(delta):
		return false
	_health[cell] = mini(maximum,current+REPAIR_HP)
	return true

# Detached durability state for future compound checkpoint. Legacy projection
# snapshot remains a kind map; the UI is not a health authority.
func durability_view() -> Dictionary:
	var rows: Dictionary = {}
	for cell in _structures:
		rows[cell] = {"kind":_structures[cell],"hp":health_at(cell),"open":gate_is_open(cell)}
	return rows

func gate_is_open(cell: Vector3i) -> bool:
	return _open_gates.has(cell)

# Trusted adapter checks actor reach and occupancy before closing.
func set_gate(cell: Variant, opened: Variant) -> bool:
	if typeof(cell) != TYPE_VECTOR3I or typeof(opened) != TYPE_BOOL or kind_at(cell) != "gate":
		return false
	if gate_is_open(cell) == opened:
		return false
	if opened:
		_open_gates[cell] = true
	else:
		_open_gates.erase(cell)
	_geometry_revision += 1
	return true

func blocks(cell: Vector3i) -> bool:
	return _structures.has(cell) and not gate_is_open(cell)

func projection_view() -> Dictionary:
	var result := snapshot()
	for cell in _open_gates:
		result[cell] = "gate_open"
	return result

# Trusted loader: validate every row before replacing any structural authority.
func restore_durability(rows: Dictionary) -> bool:
	if not _configured or rows.size() > MAX_STRUCTURES:
		return false
	var kinds: Dictionary = {}
	var health: Dictionary = {}
	var gates: Dictionary = {}
	for cell in rows:
		if typeof(cell) != TYPE_VECTOR3I or not _allowed.has(cell):
			return false
		var row: Variant = rows[cell]
		if typeof(row) != TYPE_DICTIONARY or row.size() != 3:
			return false
		if typeof(row.get("kind")) != TYPE_STRING or not MAX_HP.has(row["kind"]):
			return false
		if typeof(row.get("hp")) != TYPE_INT or row["hp"] <= 0 or row["hp"] > MAX_HP[row["kind"]]:
			return false
		if typeof(row.get("open")) != TYPE_BOOL or (row["open"] and row["kind"] != "gate"):
			return false
		kinds[cell] = row["kind"]
		health[cell] = row["hp"]
		if row["open"]:
			gates[cell] = true
	_structures = kinds
	_health = health
	_open_gates = gates
	_reinforced.clear()
	_geometry_revision += 1
	return true

# Monotonic runtime cache token; never serialized or trusted as save data.
func geometry_revision() -> int:
	return _geometry_revision

func structure_count() -> int:
	return _structures.size()

func structure_view(cell: Vector3i) -> Dictionary:
	if not _structures.has(cell):
		return {}
	var row := {"kind":kind_at(cell),"hp":health_at(cell),"open":gate_is_open(cell)}
	if _reinforced.has(cell):
		row["reinforced"] = true
	return row

# Environmental wear is independent of impact resistance.
func wear_structure(cell: Variant, amount: Variant) -> bool:
	if typeof(cell) != TYPE_VECTOR3I or not _structures.has(cell) or typeof(amount) != TYPE_INT or amount <= 0 or amount > 1000:
		return false
	return _apply_damage(cell,int(amount))

func reinforce(inventory: RefCounted, cell: Variant) -> bool:
	if typeof(cell) != TYPE_VECTOR3I or not _structures.has(cell) or _reinforced.has(cell):
		return false
	if not inventory is Inventory:
		return false
	var cost: Dictionary = REINFORCE_COST[_structures[cell]]
	var delta: Dictionary = {}
	for item in cost:
		delta[item] = -int(cost[item])
	if not inventory.apply(delta):
		return false
	# Only impact resistance changes; no healing or collider rebuild.
	_reinforced[cell] = true
	return true

static func cell_before(a: Vector3i,b: Vector3i) -> bool:
	if a.z != b.z:
		return a.z < b.z
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x

func reinforcement_snapshot() -> Array:
	var cells: Array = _reinforced.keys()
	cells.sort_custom(cell_before)
	return cells

func restore_reinforcements(cells: Array) -> bool:
	if not _configured or cells.size() > MAX_STRUCTURES:
		return false
	var staged: Dictionary = {}
	var previous := Vector3i.ZERO
	for cell in cells:
		if typeof(cell) != TYPE_VECTOR3I or not _structures.has(cell):
			return false
		if not staged.is_empty() and not cell_before(previous,cell):
			return false
		staged[cell] = true
		previous = cell
	_reinforced = staged
	return true
