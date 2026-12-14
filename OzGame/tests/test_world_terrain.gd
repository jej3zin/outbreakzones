extends SceneTree
const Terrain = preload("res://world/terrain.gd")
const Stream = preload("res://world/chunk_stream.gd")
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

func _run() -> void:
	check(Terrain.chunk_at(Vector2(-0.01, -512.01)) == Vector2i(-1,-2), "negative floor")
	check(Terrain.chunk_at(Vector2(511.99,512)) == Vector2i(0,1), "positive boundary")
	check(Terrain.wanted_chunks(Vector2i.ZERO).size() == 25, "central chunk cap")
	check(Terrain.wanted_chunks(Vector2i(-4,-4)).size() == 9, "corner clipping")
	check(Terrain.valid_chunk(Vector2i(3,3)) and not Terrain.valid_chunk(Vector2i(4,3)), "finite map bounds")
	check(Terrain.tile_at(Vector2i(0,0)) == Terrain.Terrain.ROAD, "intersection")
	check(Terrain.tile_at(Vector2i(15,6)) == Terrain.Terrain.ROAD, "road west of seam")
	check(Terrain.tile_at(Vector2i(16,6)) == Terrain.Terrain.LANE_V, "road east of seam")
	check(Terrain.tile_at(Vector2i(2,7)) == Terrain.Terrain.SIDEWALK, "sidewalk")
	var stream: Node2D = Stream.new()
	root.add_child(stream)
	stream.sync_to(Vector2.ZERO)
	check(stream.active_count() == 25 and stream.get_child_count() == 25, "bounded nodes")
	var center: TileMapLayer = stream.active_layer(Vector2i.ZERO)
	check(center.get_used_cells().size() == 256, "full chunk")
	var sample := center.get_cell_atlas_coords(Vector2i(7,8))
	check(sample.x == Terrain.tile_at(Vector2i(7,8)), "global tile classification")
	stream.sync_to(Vector2(513,0))
	check(stream.active_count() == 25 and stream.active_layer(Vector2i.ZERO) == center, "reuse overlap")
	check(not stream.has_chunk(Vector2i(-2,0)) and stream.has_chunk(Vector2i(3,0)), "stream adjacent strip")
	stream.sync_to(Vector2(-2040,-2040))
	check(stream.active_count() == 9 and not stream.has_chunk(Vector2i.ZERO), "evict distant chunk")
	stream.sync_to(Vector2.ZERO)
	check(stream.active_layer(Vector2i.ZERO).get_cell_atlas_coords(Vector2i(7,8)) == sample, "deterministic reload")
	check(stream.active_count() == stream.get_child_count(), "one layer per chunk")
	stream.queue_free()
	await process_frame
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	var player: CharacterBody2D = world.get_node("Actors/Player")
	var camera: Camera2D = player.get_node("FollowCamera")
	check(camera.limit_left == -2048 and camera.limit_right == 2048 and camera.limit_top == -2048 and camera.limit_bottom == 2048, "world camera bounds")
	check(world.get_node("Actors").y_sort_enabled, "actor depth preserved")
	check(world.get_node("East") is StaticBody2D, "physical world border")
	player.position = Vector2(2030,128)
	Input.action_press("move_right")
	for i in range(30):
		await physics_frame
	Input.action_release("move_right")
	check(player.position.x <= 2040.1 and player.position.x >= 2030, "movement cannot leave world")
	check(world.get_node("Terrain").active_count() <= 25, "stream bound during movement")
	world.queue_free()
	await process_frame
	print("OZ_WORLD_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_WORLD_PASS")
	quit(0 if failures == 0 else 1)
