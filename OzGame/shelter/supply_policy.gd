extends RefCounted
## Shelter-only topology. Not the Survival schema-4 topology.
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const VERSION: int = 1
const SEED_VERSION: int = 2
const VARIETY_VERSION: int = 3
const FOOD_VERSION: int = 4
const THERMAL_VERSION: int = 5
const WATER_VERSION: int = 6
const TREATMENT_VERSION: int = 7
const VARIETY_SOURCE_ID: int = 5
const VARIETY_SOURCE_PIXEL := Vector2i(32,128)
const VARIETY_SOURCE_CAPACITY: int = 5000
const STARTER_VARIETIES: Dictionary = {"seed_carrot":3,"seed_corn":3}
const SEED_SOURCE_ID: int = 4
const SEED_SOURCE_PIXEL := Vector2i(32,80)
const SEED_SOURCE_CAPACITY: int = 5000
const STARTER_SEEDS: int = 6
const MASS_LIMIT: int = 12000
const VOLUME_LIMIT: int = 16000

static func build(clock: RefCounted, actors: RefCounted, version: int = VERSION) -> RefCounted:
	if version not in [VERSION,SEED_VERSION,VARIETY_VERSION,FOOD_VERSION,THERMAL_VERSION,WATER_VERSION,TREATMENT_VERSION]:
		return null
	var supplies = Containers.new()
	if not supplies.configure(actors,MASS_LIMIT,VOLUME_LIMIT,version >= FOOD_VERSION,version >= THERMAL_VERSION):
		return null
	if supplies.seed_container(Vector2i(32,32),0,5000,5000,{"food":3,"water":3,"bandage":3}) != 1:
		return null
	if supplies.seed_container(Vector2i(64,32),0,MASS_LIMIT,VOLUME_LIMIT,{"cloth":2,"wood":4,"scrap":2}) != 2:
		return null
	if supplies.seed_container(Vector2i(96,80),0,MASS_LIMIT,VOLUME_LIMIT,{"wood":6,"stone":4,"scrap":4}) != 3:
		return null
	if version >= SEED_VERSION and supplies.seed_container(SEED_SOURCE_PIXEL,0,SEED_SOURCE_CAPACITY,SEED_SOURCE_CAPACITY,{"seed":STARTER_SEEDS}) != SEED_SOURCE_ID:
		return null
	if version >= VARIETY_VERSION and supplies.seed_container(VARIETY_SOURCE_PIXEL,0,VARIETY_SOURCE_CAPACITY,VARIETY_SOURCE_CAPACITY,STARTER_VARIETIES) != VARIETY_SOURCE_ID:
		return null
	if not supplies.seal():
		return null
	var session = Session.new()
	if not session.configure(clock,actors,supplies,version >= SEED_VERSION,version >= VARIETY_VERSION,version >= WATER_VERSION,version >= TREATMENT_VERSION):
		return null
	return session

static func seed_source_row(counts: Dictionary) -> Dictionary:
	return {"id":SEED_SOURCE_ID,"pixel":SEED_SOURCE_PIXEL,"floor":0,"inventory":{"schema":1,"mass_limit_g":SEED_SOURCE_CAPACITY,"volume_limit_ml":SEED_SOURCE_CAPACITY,"counts":counts.duplicate()}}

static func variety_source_row(counts: Dictionary) -> Dictionary:
	return {"id":VARIETY_SOURCE_ID,"pixel":VARIETY_SOURCE_PIXEL,"floor":0,"inventory":{"schema":1,"mass_limit_g":VARIETY_SOURCE_CAPACITY,"volume_limit_ml":VARIETY_SOURCE_CAPACITY,"counts":counts.duplicate()}}
