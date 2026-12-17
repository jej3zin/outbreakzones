extends RefCounted
## Shelter-only topology. Not the Survival schema-4 topology.
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const VERSION: int = 1
const MASS_LIMIT: int = 12000
const VOLUME_LIMIT: int = 16000

static func build(clock: RefCounted, actors: RefCounted) -> RefCounted:
	var supplies = Containers.new()
	if not supplies.configure(actors,MASS_LIMIT,VOLUME_LIMIT):
		return null
	if supplies.seed_container(Vector2i(32,32),0,5000,5000,{"food":3,"water":3,"bandage":3}) != 1:
		return null
	if supplies.seed_container(Vector2i(64,32),0,MASS_LIMIT,VOLUME_LIMIT,{"cloth":2,"wood":4,"scrap":2}) != 2:
		return null
	if supplies.seed_container(Vector2i(96,80),0,MASS_LIMIT,VOLUME_LIMIT,{"wood":6,"stone":4,"scrap":4}) != 3 or not supplies.seal():
		return null
	var session = Session.new()
	if not session.configure(clock,actors,supplies):
		return null
	return session
