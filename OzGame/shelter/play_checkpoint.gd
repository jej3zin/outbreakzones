extends RefCounted
## H04a: complete in-memory Shelter checkpoint. Never mutate a live session.
const Legacy = preload("res://outbreak/session_checkpoint.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const SCHEMA: int = 5

static func capture(sim: RefCounted, survival: RefCounted, site: RefCounted, player: Dictionary) -> Dictionary:
	if not sim is Simulation or not survival is Session or not site is Placement:
		return {}
	if not sim.owns_shelter(site) or not survival.owns_session(sim.clock,sim.registry) or not site.owns_registry(sim.registry):
		return {}
	var play: Dictionary = Legacy.capture(sim.registry,sim.regions,sim.clock,sim.controller,player)
	var supplies: Dictionary = survival.snapshot()
	if play.get("schema") != 3 or supplies.is_empty():
		return {}
	var state := {"schema":SCHEMA,"topology":Policy.TREATMENT_VERSION if survival.uses_treatment_profile() else (Policy.WATER_VERSION if survival.uses_water_profile() else (Policy.THERMAL_VERSION if survival.uses_thermal_profile() else (Policy.FOOD_VERSION if survival.uses_food_profile() else (Policy.VARIETY_VERSION if survival.uses_crop_varieties() else (Policy.SEED_VERSION if survival.uses_seed_catalog() else Policy.VERSION))))),"play":play,"survival":supplies,"structures":site.durability_view()}
	return state if not restore(state).is_empty() else {}

static func restore(state: Dictionary) -> Dictionary:
	if state.size() != 5 or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA:
		return {}
	if typeof(state.get("topology")) != TYPE_INT or state["topology"] not in [Policy.VERSION,Policy.SEED_VERSION,Policy.VARIETY_VERSION,Policy.FOOD_VERSION,Policy.THERMAL_VERSION,Policy.WATER_VERSION,Policy.TREATMENT_VERSION]:
		return {}
	for key in ["play","survival","structures"]:
		if typeof(state.get(key)) != TYPE_DICTIONARY:
			return {}
	if state["play"].get("schema") != 3:
		return {}
	var world: Dictionary = Legacy.restore(state["play"])
	if world.is_empty() or world["clock"].is_paused():
		return {}
	var survival: RefCounted = Policy.build(world["clock"],world["registry"],state["topology"])
	if survival == null or not survival.restore(state["survival"]) or survival.snapshot() != state["survival"]:
		return {}
	var site = Placement.new()
	if not site.configure(world["registry"]) or not site.restore_structures(state["structures"],survival.snapshot()["supplies"]):
		return {}
	var sim = Simulation.new()
	if not sim.configure(world["clock"],world["registry"],world["regions"],world["controller"]) or not sim.attach_shelter(site):
		return {}
	if site.durability_view() != state["structures"]:
		return {}
	world["survival"] = survival
	world["site"] = site
	world["simulation"] = sim
	return world
