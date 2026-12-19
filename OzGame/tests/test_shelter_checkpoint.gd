extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Checkpoint = preload("res://shelter/play_checkpoint.gd")
const OldCheckpoint = preload("res://survival/play_checkpoint.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func walk_to(actors: RefCounted, target: Vector2i) -> bool:
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target-pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
	return false

func _initialize() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var cell := Vector3i(10,3,0)
	check(clock.restore({"schema":1,"day_index":0,"tick_of_day":Clock.TICKS_PER_DAY-1}), "clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6), "actors")
	check(actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO), "owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120), "AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site), "attach")
	var survival: RefCounted = Policy.build(clock,actors)
	if survival == null:
		check(false,"policy")
		quit(1)
		return
	check(survival.take(2,"wood",4) and survival.take(2,"scrap",2), "real loot")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(336,80)), "walk to site")
	check(survival.build_shelter(site,cell,"gate") and site.damage_structure(cell,35), "damaged gate")
	check(survival.set_shelter_gate(site,cell,true) and walk_to(actors,Placement.center(cell)), "owner inside open gate")
	var player := {"id":1,"position":Vector2(Placement.center(cell)),"zoom":2}
	var state: Dictionary = Checkpoint.capture(sim,survival,site,player)
	check(not state.is_empty() and state.get("schema") == 5, "capture")
	if state.is_empty():
		quit(1)
		return
	check(state["structures"][cell]["hp"] == 115 and state["structures"][cell]["open"], "structure state")
	check(state["survival"]["supplies"]["pack"]["counts"] == {"wood":1}, "material conservation")
	check(OldCheckpoint.restore(state).is_empty(), "legacy refuses Shelter")
	var restored: Dictionary = Checkpoint.restore(state)
	check(not restored.is_empty(), "restore complete")
	if restored.is_empty():
		quit(1)
		return
	check(Checkpoint.capture(restored["simulation"],restored["survival"],restored["site"],player) == state, "exact roundtrip")
	check(restored["registry"] != actors and restored["site"] != site and restored["survival"] != survival, "independent authorities")
	for mode in range(9):
		var bad: Dictionary = state.duplicate(true)
		match mode:
			0: bad["schema"] = 4
			1: bad["topology"] = 99
			2: bad["structures"][cell]["hp"] = 151
			3: bad["structures"][cell]["hp"] = 0
			4: bad["structures"][cell]["open"] = false
			5: bad["structures"][cell]["kind"] = "wall"
			6: bad["structures"][Vector3i.ZERO] = {"kind":"wall","hp":200,"open":false}
			7: bad["survival"]["supplies"]["pack"]["counts"]["wood"] = 999
			8: bad["survival"]["needs"]["tick"] += 1
		check(Checkpoint.restore(bad).is_empty(), "reject corrupt section %d" % mode)
		check(Checkpoint.capture(sim,survival,site,player) == state, "live session untouched")
	check(Checkpoint.capture(sim,restored["survival"],site,player).is_empty(), "foreign session")
	check(Checkpoint.capture(sim,survival,restored["site"],player).is_empty(), "foreign site")
	check(sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,false,false,false), "live midnight")
	check(restored["simulation"].tick_survival(Vector2i.ZERO,restored["survival"],Session.Activity.REST,false,false,false), "restored midnight")
	var next: Dictionary = Checkpoint.capture(sim,survival,site,player)
	check(not next.is_empty() and next["structures"][cell]["hp"] == 113 and next == Checkpoint.capture(restored["simulation"],restored["survival"],restored["site"],player), "deterministic continuation")
	check(not survival.set_shelter_gate(site,cell,false), "cannot close on player after save")
	print("OZ_SHELTER_CHECKPOINT_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_CHECKPOINT_PASS")
	quit(0 if failures == 0 else 1)
