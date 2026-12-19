extends RefCounted
## H06f: provisional gameplay balance, not agricultural simulation.
const SEED_IDS: Array[String] = ["seed","seed_carrot","seed_corn"]
const VARIANT_IDS: Array[String] = ["seed_carrot","seed_corn"]
const DEFINITIONS: Dictionary = {
	"seed":{"label":"Genérica","maturity":3,"min_temp":12,"max_temp":30,"min_moisture":1,"dry_limit":3,"food":3,"seeds":2},
	"seed_carrot":{"label":"Cenoura","maturity":4,"min_temp":8,"max_temp":24,"min_moisture":1,"dry_limit":3,"food":4,"seeds":2},
	"seed_corn":{"label":"Milho","maturity":5,"min_temp":18,"max_temp":32,"min_moisture":2,"dry_limit":2,"food":6,"seeds":2}
}

static func definition(id: Variant) -> Dictionary:
	if typeof(id) != TYPE_STRING or not DEFINITIONS.has(id):
		return {}
	return DEFINITIONS[id].duplicate(true)

static func supports_item(id: String, seeds: bool, varieties: bool) -> bool:
	if id == "seed":
		return seeds
	if id in VARIANT_IDS:
		return seeds and varieties
	return true
