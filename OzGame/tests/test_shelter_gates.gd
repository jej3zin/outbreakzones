extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Session = preload("res://survival/session.gd")
const Placement = preload("res://shelter/placement.gd")
const ShelterProjection = preload("res://shelter/projection.gd")
const Player = preload("res://entities/player.tscn")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func walk_to(actors: RefCounted, target: Vector2i) -> bool:
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(64):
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

func _run() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	var cell := Vector3i(10,3,0)
	var origin := Vector2i(336,80)
	var target := Vector2i(336,144)
	check(actors.configure([120,120,120,120],10000,2701), "actor policy")
	check(actors.spawn_at(origin) == 1 and actors.bind_player(1), "owner")
	var supplies = Containers.new()
	check(supplies.configure(actors,12000,16000), "pack")
	check(supplies.seed_container(origin,0,12000,16000,{"wood":6,"scrap":4}) == 1 and supplies.seal(), "source")
	var session = Session.new()
	var site = Placement.new()
	check(session.configure(clock,actors,supplies) and site.configure(actors), "session")
	check(session.take(1,"wood",6) and session.take(1,"scrap",4), "materials")
	check(session.build_shelter(site,cell,"gate"), "gate closed initially")
	check(site.projection_view().get(cell) == "gate" and site.durability_view()[cell]["open"] == false, "closed state")
	check(site.blocked_at(Placement.center(cell),0) and not site.blocked_at(Placement.center(cell),1), "floor scoped")
	check(not site.can_step(Vector2i(336,90),Vector2i(0,8),0), "closed blocks movement")
	check(not site.can_sense(origin,0,target,0,80), "closed blocks perception")
	var pack_before: Dictionary = supplies.snapshot()
	var view = ShelterProjection.new()
	root.add_child(view)
	check(view.sync_view(site.projection_view(),0), "closed projection")
	var player: CharacterBody2D = Player.instantiate()
	player.position = Vector2(origin)
	root.add_child(player)
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(player.test_move(player.global_transform,Vector2(0,64)), "closed collider blocks")
	clock.set_paused(true)
	check(not session.set_shelter_gate(site,cell,true), "paused")
	clock.set_paused(false)
	check(not session.set_shelter_gate(site,cell,1), "invalid type")
	check(session.set_shelter_gate(site,cell,true) and not session.set_shelter_gate(site,cell,true), "open once")
	check(site.projection_view()[cell] == "gate_open" and site.durability_view()[cell]["open"], "open state")
	check(site.can_step(Vector2i(336,90),Vector2i(0,8),0) and site.can_sense(origin,0,target,0,80), "open passage")
	check(view.sync_view(site.projection_view(),0), "open projection")
	await physics_frame
	await physics_frame
	check(not player.test_move(player.global_transform,Vector2(0,64)), "open collider absent")
	check(walk_to(actors,Placement.center(cell)), "actor in gate")
	check(not session.set_shelter_gate(site,cell,false), "no closing on actor")
	check(walk_to(actors,origin) and session.set_shelter_gate(site,cell,false), "close after departure")
	check(view.sync_view(site.projection_view(),0), "closed again")
	await physics_frame
	await physics_frame
	check(player.test_move(player.global_transform,Vector2(0,64)), "collision restored")
	check(supplies.snapshot() == pack_before, "gate operation no resource mutation")
	check(session.set_shelter_gate(site,cell,true) and site.damage_structure(cell,150), "destroy open gate")
	check(site.projection_view().is_empty() and site.durability_view().is_empty(), "no ghost gate")
	check(view.sync_view(site.projection_view(),0) and view.visible_count() == 0, "destroy projection")
	check(session.build_shelter(site,cell,"gate") and not site.durability_view()[cell]["open"], "rebuilt gate closed")
	check(supplies.pack_view(1)["counts"].is_empty(), "rebuild paid")
	check(actors.mark_dead(1) and not session.set_shelter_gate(site,cell,true), "dead owner blocked")
	player.queue_free()
	view.queue_free()
	await process_frame
	print("OZ_SHELTER_GATES_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_GATES_PASS")
	quit(0 if failures == 0 else 1)
