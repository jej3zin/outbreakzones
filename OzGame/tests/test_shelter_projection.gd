extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Policy = preload("res://shelter/supply_policy.gd")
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

# Follow the authoritative movement limit, rather than teleporting a player.
func walk_to(actors: RefCounted, target: Vector2i) -> bool:
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target - pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
	return false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var clock = Clock.new()
	var actors = Registry.new()
	check(actors.configure([120,120,120,120],10000,2701), "actor policy")
	check(actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1), "owner")
	var session = Policy.build(clock,actors)
	if session == null:
		check(false, "Shelter policy")
		quit(1)
		return
	check(session.status_view()["pack"]["counts"].is_empty(), "no free items")
	check(session.take(2,"wood",4) and session.take(2,"scrap",2), "source 2")
	check(walk_to(actors,Vector2i(64,80)) and walk_to(actors,Vector2i(96,80)), "reach source 3 in bounded steps")
	check(session.take(3,"wood",4) and session.take(3,"stone",2) and session.take(3,"scrap",1), "source 3")
	check(walk_to(actors,Vector2i(336,80)), "reach site in bounded steps")
	var site = Placement.new()
	check(site.configure(actors), "configure site")
	var a := Vector3i(10,3,0)
	var b := Vector3i(11,3,0)
	var c := Vector3i(10,4,0)
	check(session.build_shelter(site,a,"wall"), "wall fits real pack")
	check(walk_to(actors,Vector2i(368,80)), "approach gate from north")
	check(session.build_shelter(site,b,"gate"), "gate")
	check(walk_to(actors,Vector2i(310,80)) and walk_to(actors,Vector2i(310,144)), "approach barricade around wall")
	check(session.build_shelter(site,c,"barricade"), "barricade")
	check(session.status_view()["pack"]["counts"].is_empty(), "exact material conservation")
	var state: Dictionary = site.snapshot()
	if failures > 0:
		print("OZ_SHELTER_PROJECTION_TESTS: %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	var view = ShelterProjection.new()
	root.add_child(view)
	check(view.sync_view(state,0) and view.visible_count() == 3, "three physical projections")
	check(view.sync_view(state,0) and view.get_child_count() == 3, "idempotent projection")
	var bad: Dictionary = state.duplicate(true)
	bad[Vector3i.ZERO] = "wall"
	check(not view.sync_view(bad,0) and view.visible_count() == 3, "invalid state atomic")
	check(not view.sync_view(state,2) and view.visible_count() == 3, "invalid floor")
	var player: CharacterBody2D = Player.instantiate()
	player.position = Vector2(288,112)
	root.add_child(player)
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(player.test_move(player.global_transform,Vector2(64,0)), "ground collider stops real player body")
	check(view.sync_view(state,1) and view.visible_count() == 0, "upper floor hidden")
	await physics_frame
	await physics_frame
	check(not player.test_move(player.global_transform,Vector2(64,0)), "upper floor no ghost collider")
	check(view.sync_view(state,0) and view.visible_count() == 3, "return to ground")
	await physics_frame
	await physics_frame
	check(player.test_move(player.global_transform,Vector2(64,0)), "ground collider restored")
	check(view.sync_view({},0) and view.visible_count() == 0 and site.snapshot() == state, "projection cannot mutate construction")
	player.queue_free()
	view.queue_free()
	await process_frame
	print("OZ_SHELTER_PROJECTION_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_PROJECTION_PASS")
	quit(0 if failures == 0 else 1)
