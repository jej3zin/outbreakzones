extends CharacterBody2D
## Foundation movement; provisional tuning, independent of rendering.
const WALK_SPEED: float = 110.0
const SPRINT_SPEED: float = 170.0
const CROUCH_SPEED: float = 65.0
var facing: Vector2 = Vector2.DOWN
const DODGE_SPEED: float = 420.0
const DODGE_TICKS: int = 6
const DODGE_COOLDOWN: int = 45
var _outbreak_dodge_enabled: bool = false
var _dodge_ticks: int = 0
var _dodge_cooldown: int = 0
var _dodge_direction := Vector2.ZERO
var _survival_sprint_allowed: bool = true
var _survival_sleeping: bool = false
var _survival_activity: int = 0

static func motion_for(direction: Vector2, sprint: bool, crouch: bool) -> Vector2:
	var speed: float = CROUCH_SPEED if crouch else (SPRINT_SPEED if sprint else WALK_SPEED)
	return direction.limit_length(1.0) * speed

func _physics_process(_delta: float) -> void:
	_survival_activity = 0
	if _survival_sleeping:
		velocity = Vector2.ZERO
		return
	if _dodge_cooldown > 0:
		_dodge_cooldown -= 1
	if _dodge_ticks > 0:
		_dodge_ticks -= 1
		_survival_activity = 1 # DEV dodge remains separately gated; count as movement.
		velocity = _dodge_direction * DODGE_SPEED
		move_and_slide()
		if get_slide_collision_count() > 0:
			_dodge_ticks = 0
		return
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if not direction.is_zero_approx():
		facing = direction.normalized()
	var sprint: bool = Input.is_action_pressed(&"move_sprint") and _survival_sprint_allowed
	var crouch: bool = Input.is_action_pressed(&"move_crouch")
	velocity = motion_for(direction, sprint, crouch)
	move_and_slide()
	if not direction.is_zero_approx():
		_survival_activity = 2 if sprint and not crouch else 1

func enable_outbreak_dodge(enabled: bool) -> void:
	_outbreak_dodge_enabled = enabled
	reset_outbreak_dodge()

func request_outbreak_dodge(direction: Vector2 = Vector2.ZERO) -> bool:
	if _survival_sleeping or not _survival_sprint_allowed or not _outbreak_dodge_enabled or _dodge_cooldown > 0 or _dodge_ticks > 0 or not direction.is_finite():
		return false
	if direction.is_zero_approx():
		direction = Input.get_vector(&"move_left",&"move_right",&"move_up",&"move_down")
	if direction.is_zero_approx():
		direction = facing
	if direction.is_zero_approx():
		return false
	_dodge_direction = direction.normalized()
	facing = _dodge_direction
	_dodge_ticks = DODGE_TICKS
	_dodge_cooldown = DODGE_COOLDOWN
	return true

func outbreak_dodge_remaining() -> int:
	return _dodge_cooldown

func cancel_outbreak_dodge() -> void:
	_dodge_ticks = 0
	_dodge_direction = Vector2.ZERO
	velocity = Vector2.ZERO

func reset_outbreak_dodge() -> void:
	cancel_outbreak_dodge()
	_dodge_cooldown = 0
	_survival_activity = 0

func set_survival_controls(sprint_allowed: bool, sleeping: bool) -> void:
	_survival_sprint_allowed = sprint_allowed
	_survival_sleeping = sleeping
	if sleeping or (not sprint_allowed and _dodge_ticks > 0):
		cancel_outbreak_dodge()
	if sleeping:
		_survival_activity = 0

func survival_activity() -> int:
	return _survival_activity
