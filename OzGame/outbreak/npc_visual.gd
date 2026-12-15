extends Node2D
## Presentation only: one view per stable actor ID, no movement or combat authority.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Infection = preload("res://outbreak/infection_state.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
const ATLAS = preload("res://assets/outbreak/npc_atlas_64.svg")
enum Appearance { CIVILIAN, AFFECTED, FLEEING, INFECTED }
enum Pose { IDLE, STEP_A, STEP_B, ATTACK }
var _sprite: Sprite2D
var _actor_id: int = 0
var _appearance: int = Appearance.CIVILIAN
var _pose: int = Pose.IDLE
var _health: int = Registry.MAX_HEALTH
var _last_pixel := Vector2i.ZERO
var _has_sample: bool = false

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "Visual"
	_sprite.texture = ATLAS
	_sprite.hframes = 4
	_sprite.vframes = 4
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Match the Foundation player's 64 px canvas and foot anchor.
	_sprite.position = Vector2(0, -24)
	add_child(_sprite)

func apply_view(actor: Dictionary, decision: Dictionary, tick: int) -> bool:
	if _sprite == null or actor.is_empty() or tick < 0:
		return false
	var id: int = actor["id"]
	if id <= 0 or (_actor_id != 0 and _actor_id != id) or actor["state"] == Registry.State.DEAD:
		return false
	_actor_id = id
	var pixel: Vector2i = actor["pixel"]
	var delta := pixel - _last_pixel if _has_sample else Vector2i.ZERO
	position = Vector2(pixel)
	var old_appearance := _appearance
	_appearance = Appearance.CIVILIAN
	if actor["state"] == Registry.State.TRANSFORMED:
		_appearance = Appearance.INFECTED
	elif actor["state"] == Registry.State.FLEE:
		_appearance = Appearance.FLEEING
	elif actor["infection"]["stage"] != Infection.Stage.HEALTHY:
		_appearance = Appearance.AFFECTED
	_pose = Pose.IDLE
	if delta != Vector2i.ZERO:
		@warning_ignore("integer_division")
		_pose = Pose.STEP_A if (tick / 6) % 2 == 0 else Pose.STEP_B
		if delta.x != 0:
			_sprite.flip_h = delta.x < 0
	var intent: Dictionary = decision.get("intent", {})
	if _appearance == Appearance.INFECTED and intent.get("state") == Brain.State.ATTACK:
		# This is an intent pose, not a claim that damage was accepted.
		_pose = Pose.ATTACK
	_sprite.frame_coords = Vector2i(_pose, _appearance)
	_last_pixel = pixel
	_has_sample = true
	var new_health: int = actor["health"]
	if new_health != _health or old_appearance != _appearance:
		_health = new_health
		queue_redraw()
	return true

func reset_motion() -> void:
	_has_sample = false
	if _sprite != null:
		_sprite.flip_h = false
		_pose = Pose.IDLE
		_sprite.frame_coords = Vector2i(_pose, _appearance)

func visual_state() -> Dictionary:
	return {"id": _actor_id, "appearance": _appearance, "pose": _pose, "health": _health}

func _draw() -> void:
	if _health > 0 and (_appearance == Appearance.INFECTED or _health < Registry.MAX_HEALTH):
		draw_rect(Rect2(-16,-56,32,5),Color("#263239"))
		var ratio := float(_health)/Registry.MAX_HEALTH
		var color := Color("#db6964") if _appearance == Appearance.INFECTED else Color("#d7ad65")
		draw_rect(Rect2(-15,-55,floorf(30.0*ratio),3),color)
