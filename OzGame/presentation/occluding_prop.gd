extends StaticBody2D
## Visual-only fade when a character is behind this prototype tall prop.
## Foot anchors are at the root; collider and gameplay state are never changed.
@export var target_path: NodePath
@onready var _target: Node2D = get_node_or_null(target_path) as Node2D
@onready var _visual: Sprite2D = $Visual

static func alpha_for_offset(local_offset: Vector2) -> float:
	return 0.45 if absf(local_offset.x) <= 24.0 and local_offset.y >= -56.0 and local_offset.y < 0.0 else 1.0

func update_occlusion() -> void:
	var alpha: float = 1.0
	if is_instance_valid(_target):
		alpha = alpha_for_offset(to_local(_target.global_position))
	var tint: Color = _visual.self_modulate
	tint.a = alpha
	_visual.self_modulate = tint

func _process(_delta: float) -> void:
	update_occlusion()
