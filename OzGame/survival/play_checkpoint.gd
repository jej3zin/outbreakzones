extends RefCounted
## Trusted DEV topology version 1; save data cannot redefine positions or capacities.
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const VERSION: int = 1
const ITEM_IDS: Array[String] = ["food","water","bandage","cloth","wood","stone","scrap"]
const SOURCE_COUNT: int = 2

static func build(clock: RefCounted, actors: RefCounted) -> RefCounted:
	var supplies = Containers.new()
	if not supplies.configure(actors,5000,5000):
		return null
	if supplies.seed_container(Vector2i(32,32),0,5000,5000,{"food":3,"water":3,"bandage":3}) != 1:
		return null
	if supplies.seed_container(Vector2i(64,32),0,5000,5000,{"cloth":2,"wood":1,"scrap":1}) != 2 or not supplies.seal():
		return null
	var survival = Session.new()
	if not survival.configure(clock,actors,supplies):
		return null
	return survival

static func capture(play: Dictionary, survival: RefCounted) -> Dictionary:
	if typeof(play.get("schema")) != TYPE_INT or play["schema"] != 3 or not survival is Session:
		return {}
	var snapshot: Dictionary = survival.snapshot()
	if snapshot.is_empty() or snapshot["clock"] != play.get("clock") or snapshot["registry"] != play.get("registry"):
		return {}
	var state := {"schema":4,"topology":VERSION,"play":play.duplicate(true),"survival":snapshot}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if state.size() != 4 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != 4 or typeof(state.get("topology")) != TYPE_INT or state["topology"] != VERSION:
		return {}
	if typeof(state.get("play")) != TYPE_DICTIONARY or typeof(state.get("survival")) != TYPE_DICTIONARY or state["play"].get("schema") != 3:
		return {}
	var world: Dictionary = Checkpoint.restore(state["play"])
	if world.is_empty() or world["clock"].is_paused():
		return {}
	var survival: RefCounted = build(world["clock"],world["registry"])
	if survival == null or not survival.restore(state["survival"]):
		return {}
	if survival.snapshot() != state["survival"]:
		return {}
	world["survival"] = survival
	return world
