extends SceneTree
const World = preload("res://world/world.tscn")
const Terrain = preload("res://world/terrain.gd")
const Route = preload("res://performance/world_route.gd")
const Layout = preload("res://world/building_layout.gd")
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
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	var terrain: Node2D = world.get_node("Terrain")
	var buildings: Node2D = world.get_node("Buildings")
	var route := Route.positions()
	check(route.size() == 64, "all map regions")
	var unique: Dictionary = {}
	var adjacency := true
	for i in range(route.size()):
		var center := Terrain.chunk_at(route[i])
		unique[center] = true
		if i > 0:
			var difference := center - Terrain.chunk_at(route[i - 1])
			adjacency = adjacency and absi(difference.x) + absi(difference.y) == 1
	check(unique.size() == 64 and adjacency, "unique adjacent snake route")
	var state: Dictionary = world.snapshot_state()
	var valid := true
	var roof_valid := true
	var count_valid := true
	var steps: int = 0
	for pass_index in range(2):
		if pass_index == 1:
			route.reverse()
		for pixel in route:
			state["position"] = pixel
			if not world.restore_state(state):
				valid = false
				continue
			var center := Terrain.chunk_at(pixel)
			var wanted := Terrain.wanted_chunks(center)
			count_valid = count_valid and terrain.active_count() == wanted.size() and terrain.get_child_count() == wanted.size()
			count_valid = count_valid and buildings.active_count() <= Terrain.MAX_ACTIVE and buildings.get_child_count() == buildings.active_count()
			for chunk in wanted:
				count_valid = count_valid and terrain.has_chunk(chunk)
				var descriptor := Layout.descriptor(chunk)
				var building: Node2D = buildings.building_at(chunk)
				if descriptor.is_empty():
					count_valid = count_valid and building == null
				else:
					count_valid = count_valid and building != null
					if building != null:
						roof_valid = roof_valid and building.roof_visible() and building.building_id == descriptor["id"]
			steps += 1
			await process_frame
	check(valid and steps == 128, "128 relocations complete")
	check(count_valid, "exact region ownership and bounded nodes")
	check(roof_valid, "all exterior roofs visible")
	state["position"] = Vector2(208,224)
	check(world.restore_state(state), "interior relocation")
	var house: Node2D = buildings.building_at(Vector2i.ZERO)
	check(house != null and not house.roof_visible(), "current interior hides roof")
	state["position"] = Vector2(528,16)
	check(world.restore_state(state), "neighbor relocation")
	check(house.roof_visible() and buildings.interior_id().is_empty(), "previous interior restored")
	state["position"] = Vector2(208,224)
	check(world.restore_state(state), "return interior")
	state["position"] = Vector2(-2032,-2032)
	check(world.restore_state(state), "evict hidden building")
	check(buildings.building_at(Vector2i.ZERO) == null and buildings.interior_id().is_empty(), "eviction clears hidden pointer")
	state["position"] = Vector2(16,16)
	check(world.restore_state(state), "reload origin")
	check(buildings.building_at(Vector2i.ZERO).roof_visible(), "reloaded roof visible")
	world.queue_free()
	await process_frame
	print("OZ_STREAM_TESTS: %d checks, %d failures, %d relocations" % [checks, failures, steps])
	if failures == 0:
		print("OZ_STREAM_PASS")
	quit(0 if failures == 0 else 1)
