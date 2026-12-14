extends SceneTree
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Hordes = preload("res://outbreak/horde_groups.gd")
const Layout = preload("res://world/building_layout.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func make_registry():
	var r = Registry.new()
	check(r.configure([1, 1, 1, 1], 10000, 7), "registry configured")
	r.sync_active(Vector2i.ZERO)
	return r

func _initialize() -> void:
	var r = make_registry()
	var sim = Regions.new()
	check(not sim.refresh() and sim.region(Vector2i.ZERO).is_empty(), "unconfigured region")
	check(not sim.configure(r, 0, 40, 30, 80) and not sim.configure(r, 50, 40, 30, 40), "invalid thresholds")
	check(sim.configure(r, 50, 40, 30, 80) and not sim.configure(r, 50, 40, 30, 80), "immutable policy")
	var center := Vector2i.ZERO
	var remote := Vector2i(3, 3)
	var a: int = r.spawn(center)
	var b: int = r.spawn(center)
	var far: int = r.spawn(remote)
	check(sim.refresh() and sim.region(center)["healthy"] == 2 and sim.region(remote)["healthy"] == 1, "all regions counted even inactive")
	check(sim.region(center)["era"] == Regions.Era.CIVILIZATION and sim.region(remote)["era"] == Regions.Era.CIVILIZATION, "civilization")
	check(r.expose(a) and sim.refresh() and sim.region(center)["era"] == Regions.Era.INFECTION and sim.region(center)["affected"] == 1, "exposure regional infection")
	check(r.advance_ticks(4) and sim.refresh() and sim.region(center)["transformed"] == 1 and sim.region(center)["era"] == Regions.Era.INFECTION, "services prevent premature collapse")
	var before: Dictionary = sim.region(center)
	check(not sim.set_conditions(center, -1, 30) and not sim.set_conditions(center, 40.0, 30) and not sim.set_conditions(Vector2i(9, 9), 40, 30) and sim.region(center) == before, "invalid conditions atomic")
	check(sim.set_conditions(center, 40, 100) and sim.refresh() and sim.region(center)["era"] == Regions.Era.COLLAPSE, "pressure and services collapse")
	check(sim.refresh() and sim.region(center)["era"] == Regions.Era.COLLAPSE, "order delays survival")
	check(sim.set_conditions(center, 40, 30) and sim.refresh() and sim.region(center)["era"] == Regions.Era.SURVIVAL, "regional survival")
	check(sim.region(remote)["era"] == Regions.Era.CIVILIZATION and sim.region(remote)["healthy"] == 1, "remote unaffected")
	check(sim.set_conditions(center, 100, 100) and sim.refresh() and sim.region(center)["era"] == Regions.Era.SURVIVAL, "remaining threat blocks recovery")
	check(r.mark_dead(a) and sim.refresh() and sim.region(center)["era"] == Regions.Era.RECONSTRUCTION, "survivor and restored conditions")
	check(sim.region(center)["dead"] == 1 and sim.region(center)["healthy"] == 1, "dead counted once")
	var copied: Dictionary = sim.region(center)
	copied["healthy"] = 999
	check(sim.region(center)["healthy"] == 1, "view independent")
	check(r.relocate(b, Vector2i(1, 0)) and sim.refresh() and sim.region(center)["healthy"] == 0 and sim.region(Vector2i(1, 0))["healthy"] == 1, "regional ownership follows registry")
	check(r.count() == 3 and r.entity(far)["id"] == far, "no duplicate population")
	check(sim.set_conditions(Vector2i(-4, -4), 0, 0) and sim.refresh() and sim.region(Vector2i(-4, -4))["era"] == Regions.Era.CIVILIZATION, "empty region no invented population")

	var h = make_registry()
	var h1: int = h.spawn_at(Vector2i(32, 32))
	var h2: int = h.spawn_at(Vector2i(42, 32))
	var h3: int = h.spawn_at(Vector2i(52, 32))
	var lone: int = h.spawn_at(Vector2i(80, 32))
	var civil: int = h.spawn_at(Vector2i(36, 32))
	for id in [h1, h2, h3, lone]:
		h.expose(id)
	h.advance_ticks(4)
	var groups: Array = Hordes.groups(h, 10, 2)
	check(groups.size() == 1 and groups[0]["members"] == [h1, h2, h3], "connected group transitive, no civilian")
	check(groups[0]["group_id"] == h1 and groups == Hordes.groups(h, 10, 2), "deterministic group")
	check(Hordes.groups(h, 10, 4).is_empty() and Hordes.groups(h, 0, 2).is_empty(), "group bounds")
	check(h.mark_dead(h2) and Hordes.groups(h, 10, 2).is_empty(), "bridge death separates group")
	check(h.count() == 5 and h.entity(civil)["state"] == Registry.State.ROUTINE, "group does not mutate registry")
	check(h.sync_active(Vector2i(3, 3)) and Hordes.groups(h, 10, 2).is_empty(), "inactive excluded")
	var w = make_registry()
	var origin: Vector2i = Layout.descriptor(Vector2i.ZERO)["origin"]
	var inside: int = w.spawn_at(origin + Vector2i(30, 18))
	var outside: int = w.spawn_at(origin + Vector2i(30, -10))
	var upper: int = w.spawn_at(origin + Vector2i(30, 18), 1)
	for id in [inside, outside, upper]:
		w.expose(id)
	w.advance_ticks(4)
	check(inside > 0 and outside > 0 and upper > 0 and Hordes.groups(w, 80, 2).is_empty(), "walls and floors separate groups")
	print("OZ_REGIONAL_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_REGIONAL_PASS")
	quit(0 if failures == 0 else 1)
