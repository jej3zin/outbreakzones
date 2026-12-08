extends SceneTree
const Player = preload("res://entities/player.gd")
const Bindings = preload("res://core/movement_bindings.gd")
const Arena = preload("res://scenes/arena.tscn")
var failures: int = 0
var checks: int = 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run() -> void:
	for action in Bindings.ACTIONS:
		check(InputMap.has_action(action), "action registered: " + str(action))
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
		check(is_equal_approx(Player.motion_for(direction, false, false).length(), Player.WALK_SPEED), "normalized " + str(direction))
	check(Player.motion_for(Vector2.ZERO, true, false) == Vector2.ZERO, "idle")
	check(is_equal_approx(Player.motion_for(Vector2.RIGHT, true, false).length(), Player.SPRINT_SPEED), "sprint")
	check(is_equal_approx(Player.motion_for(Vector2.RIGHT, true, true).length(), Player.CROUCH_SPEED), "crouch priority")
	check(not Bindings.rebind(&"unknown_action", KEY_UP), "unknown action rejected")
	check(not Bindings.rebind(&"move_up", KEY_A), "duplicate rejected")
	check(Bindings.rebind(&"move_up", KEY_UP), "remap")
	var events := InputMap.action_get_events(&"move_up")
	check(events.size() == 1 and events[0] is InputEventKey and events[0].physical_keycode == KEY_UP, "remap effective")
	check(Bindings.rebind(&"move_up", KEY_W), "restore default")
	var arena = Arena.instantiate()
	root.add_child(arena)
	var actor: CharacterBody2D = arena.get_node("Player")
	await process_frame
	var initial := actor.position
	Input.action_press(&"move_right")
	await _frames(30)
	Input.action_release(&"move_right")
	await _frames(2)
	check(actor.position.x > initial.x + 35.0 and actor.position.x < initial.x + 65.0, "WASD action moves actual body")
	check(absf(actor.position.y - initial.y) < 0.01, "horizontal movement")
	var stopped := actor.position
	await _frames(4)
	check(actor.position.distance_to(stopped) < 0.01, "stops on release")
	actor.position = Vector2(470,180)
	Input.action_press(&"move_right")
	await _frames(60)
	Input.action_release(&"move_right")
	await _frames(2)
	check(actor.position.x <= 485.0 and actor.position.x >= 480.0, "solid obstacle stops movement")
	actor.position = Vector2(120,180)
	Input.action_press(&"move_left")
	Input.action_press(&"move_right")
	await _frames(5)
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	await _frames(2)
	check(absf(actor.position.x - 120.0) < 0.01, "opposed inputs cancel")
	arena.queue_free()
	await process_frame
	print("OZ_MOVEMENT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_MOVEMENT_PASS")
	quit(0 if failures == 0 else 1)
