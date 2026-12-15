extends Node2D
const WorldClock = preload("res://core/world_clock.gd")
const FrameProbe = preload("res://performance/frame_probe.gd")
var _clock = WorldClock.new()
@onready var _status: Label = $HUD/Status

func _ready() -> void:
	if "--oz-outbreak" in OS.get_cmdline_user_args():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--oz-world") or arg == "--oz-perf":
				push_error("Conflicting Outbreak preview arguments")
				get_tree().quit(1)
				return
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file", "res://outbreak/outbreak.tscn")
		return
	if "--oz-world" in OS.get_cmdline_user_args():
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file", "res://world/world.tscn")
		return
	if Engine.physics_ticks_per_second != WorldClock.TICKS_PER_SECOND:
		push_error("Unexpected physics tick rate")
		get_tree().quit(1)
		return
	_refresh()
	print("OZ_CORE_READY")
	if "--oz-perf" in OS.get_cmdline_user_args():
		add_child(FrameProbe.new())

func _physics_process(_delta: float) -> void:
	if not _clock.advance_ticks():
		push_error("World clock overflow")
		get_tree().quit(1)
		return
	_refresh()

func _refresh() -> void:
	_status.text = "OzGame | Foundation\nDia %d — %s" % [_clock.day_index() + 1, _clock.time_text()]
