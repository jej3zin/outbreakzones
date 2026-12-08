extends CharacterBody2D
## Foundation movement; provisional tuning, independent of rendering.
const WALK_SPEED: float = 110.0
const SPRINT_SPEED: float = 170.0
const CROUCH_SPEED: float = 65.0
var facing: Vector2 = Vector2.DOWN

static func motion_for(direction: Vector2, sprint: bool, crouch: bool) -> Vector2:
	var speed: float = CROUCH_SPEED if crouch else (SPRINT_SPEED if sprint else WALK_SPEED)
	return direction.limit_length(1.0) * speed

func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if not direction.is_zero_approx():
		facing = direction.normalized()
	velocity = motion_for(direction, Input.is_action_pressed(&"move_sprint"), Input.is_action_pressed(&"move_crouch"))
	move_and_slide()
