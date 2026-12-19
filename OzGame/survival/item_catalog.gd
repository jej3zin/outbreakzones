extends RefCounted
## Stable DEV item identifiers. Physical values are provisional gameplay data.
const ITEMS: Dictionary = {
	"water": {"mass_g": 500, "volume_ml": 550, "max_quantity": 20},
	"food": {"mass_g": 300, "volume_ml": 400, "max_quantity": 20},
	"cloth": {"mass_g": 100, "volume_ml": 200, "max_quantity": 50},
	"bandage": {"mass_g": 50, "volume_ml": 100, "max_quantity": 30},
	"wood": {"mass_g": 1000, "volume_ml": 1500, "max_quantity": 20},
	"stone": {"mass_g": 750, "volume_ml": 400, "max_quantity": 20},
	"scrap": {"mass_g": 250, "volume_ml": 150, "max_quantity": 40},
	"seed": {"mass_g": 10, "volume_ml": 20, "max_quantity": 50},
	"seed_carrot": {"mass_g": 10, "volume_ml": 20, "max_quantity": 50},
	"seed_corn": {"mass_g": 10, "volume_ml": 20, "max_quantity": 50},
	"food_fresh": {"mass_g": 300, "volume_ml": 400, "max_quantity": 20},
	"food_carrot": {"mass_g": 300, "volume_ml": 400, "max_quantity": 20},
	"food_corn": {"mass_g": 300, "volume_ml": 400, "max_quantity": 20},
	"food_dried": {"mass_g": 200, "volume_ml": 250, "max_quantity": 20}
}

static func has_item(id: String) -> bool:
	return ITEMS.has(id)

static func definition(id: String) -> Dictionary:
	if not has_item(id):
		return {}
	return ITEMS[id].duplicate(true)
