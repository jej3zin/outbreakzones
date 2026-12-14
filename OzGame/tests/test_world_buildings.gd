extends SceneTree
const Layout = preload("res://world/building_layout.gd")
const Terrain = preload("res://world/terrain.gd")
const World = preload("res://world/world.tscn")
var checks: int = 0
var failures: int = 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func move(action: String, ticks: int) -> void:
	Input.action_press(action)
	for i in range(ticks):
		await physics_frame
	Input.action_release(action)
	await physics_frame

func _run() -> void:
	var first := Layout.descriptor(Vector2i.ZERO)
	check(first["id"] == "building:0:0:0", "stable identity")
	check(first == Layout.descriptor(Vector2i.ZERO), "deterministic descriptor")
	check(Layout.descriptor(Vector2i(4,0)).is_empty(), "out-of-bounds rejected")
	check(Layout.wall_rects().size() == 7, "seven wall segments")
	check(not Layout.inside(Vector2(96,161)) and Layout.inside(Vector2(96,159)), "threshold")
	check(not Layout.inside(Vector2(0,100)), "wall outside interior")
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	var player: CharacterBody2D = world.get_node("Actors/Player")
	var buildings: Node2D = world.get_node("Buildings")
	var house: Node2D = buildings.building_at(Vector2i.ZERO)
	check(house != null, "origin building")
	check(buildings.active_count() <= Terrain.MAX_ACTIVE, "bounded active buildings")
	check(house.wall_count() == 7, "physical walls")
	check(house.roof_visible(), "roof visible from outside")
	# Walk against the west wall, at a height without an opening.
	player.position = Vector2(90,190)
	await physics_frame
	await move("move_right", 35)
	check(player.position.x <= 104.1 and player.position.x >= 90, "wall collision blocks entry")
	check(house.roof_visible(), "wall impact does not hide roof")
	# Cross the open southern doorway using actual movement.
	player.position = Vector2(208,304)
	await physics_frame
	await move("move_up", 50)
	check(player.position.y < 260 and player.position.y > 200, "enter via south doorway")
	check(buildings.interior_id() == first["id"], "interior identity")
	check(not house.roof_visible(), "roof hidden inside")
	var collider := house.get_node_or_null("Walls/Wall_0/CollisionShape2D") as CollisionShape2D
	check(collider != null and not collider.disabled, "roof independent of collision")
	# Cross the aligned internal doorway.
	await move("move_up", 40)
	check(player.position.y < 188 and player.position.y > 130, "internal passage")
	check(not house.roof_visible(), "roof remains hidden in second room")
	# Go back out using the same door.
	await move("move_down", 100)
	check(player.position.y > 272, "exit via doorway")
	check(house.roof_visible() and buildings.interior_id().is_empty(), "roof restored")
	check(not world.change_floor(), "stairs unavailable outside")
	player.position = Vector2(260,228)
	await physics_frame
	check(world.change_floor() and world.floor_level() == 1, "ascend at stairs")
	check(house.floor_level() == 1 and player.collision_mask == 5, "upper visual and isolated door collision")
	check(world.snapshot_state().get("floor") == 1, "upper floor in snapshot")
	player.position = Vector2(208,240)
	await physics_frame
	await move("move_down", 60)
	check(player.position.y <= 252.1, "upper entrance physically closed")
	check(not world.change_floor(), "no transition away from stairs")
	player.position = Vector2(260,228)
	await physics_frame
	check(world.change_floor() and world.floor_level() == 0, "descend at stairs")
	check(house.floor_level() == 0 and player.collision_mask == 1, "ground state restored")
	check(not world.snapshot_state().has("floor"), "ground snapshot remains schema 1")
	player.position = Vector2(-2040,-2040)
	await physics_frame
	await physics_frame
	check(buildings.building_at(Vector2i.ZERO) == null, "distant building evicted")
	player.position = Vector2(16,16)
	await physics_frame
	await physics_frame
	var reloaded: Node2D = buildings.building_at(Vector2i.ZERO)
	check(reloaded != null and reloaded.building_id == first["id"], "stable building reloaded")
	check(reloaded.wall_count() == 7 and reloaded.roof_visible(), "reloaded collisions and roof")
	check(buildings.get_child_count() == buildings.active_count(), "no duplicate scene nodes")
	world.queue_free()
	await process_frame
	print("OZ_BUILDINGS_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_BUILDINGS_PASS")
	quit(0 if failures == 0 else 1)
