extends SceneTree
const Arena = preload("res://scenes/arena.tscn")
const Camera = preload("res://presentation/follow_camera.gd")
const Prop = preload("res://presentation/occluding_prop.gd")
var failures: int = 0
var checks: int = 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var arena: Node2D = Arena.instantiate()
	root.add_child(arena)
	await process_frame
	var player: CharacterBody2D = arena.get_node("Player")
	var cam: Camera2D = player.get_node("FollowCamera")
	var prop: StaticBody2D = arena.get_node("Tree")
	var visual: Sprite2D = player.get_node("Visual")
	var tree_visual: Sprite2D = prop.get_node("Visual")
	var collider: CollisionShape2D = prop.get_node("CollisionShape2D")
	check(arena.y_sort_enabled, "world siblings sorted by foot Y")
	check(player.get_parent() == prop.get_parent() and player.z_index == prop.z_index, "same depth layer")
	check(cam.enabled and cam.get_parent() == player, "camera follows actor")
	check(cam.limit_left == 0 and cam.limit_top == 0 and cam.limit_right == 640 and cam.limit_bottom == 360, "camera bounds")
	check(cam.zoom == Vector2.ONE, "initial integer zoom")
	cam.set_zoom_level(99)
	check(cam.zoom == Vector2(3,3) and cam.zoom_level() == Camera.MAX_LEVEL, "upper zoom bound")
	cam.set_zoom_level(-99)
	check(cam.zoom == Vector2.ONE and cam.zoom_level() == Camera.MIN_LEVEL, "lower zoom bound")
	cam.set_zoom_level(2)
	check(cam.zoom == Vector2(2,2), "intermediate zoom")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	cam._unhandled_input(wheel)
	check(cam.zoom == Vector2(3,3), "wheel zoom in")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	cam._unhandled_input(wheel)
	check(cam.zoom == Vector2(2,2), "wheel zoom out")
	check(visual.texture.get_size() == Vector2(64,64), "player texture 64x64")
	check(tree_visual.texture.get_size() == Vector2(64,64), "prop texture 64x64")
	check(visual.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and tree_visual.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest sampling")
	check(visual.position.y == -24.0 and tree_visual.position.y == -24.0, "foot anchor offset")
	player.position = Vector2(320,95)
	prop.update_occlusion()
	check(is_equal_approx(tree_visual.self_modulate.a, 0.45), "behind prop fade")
	check(cam.global_position.is_equal_approx(player.global_position), "camera transform follows actor")
	check(not collider.disabled and prop.collision_layer == 1, "fade preserves collision")
	player.position = Vector2(320,145)
	prop.update_occlusion()
	check(is_equal_approx(tree_visual.self_modulate.a, 1.0), "front full opacity")
	player.position = Vector2(400,95)
	prop.update_occlusion()
	check(is_equal_approx(tree_visual.self_modulate.a, 1.0), "outside footprint full opacity")
	check(Prop.alpha_for_offset(Vector2(0,-57)) == 1.0, "occlusion range bound")
	arena.queue_free()
	await process_frame
	print("OZ_DEPTH_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_DEPTH_PASS")
	quit(0 if failures == 0 else 1)
