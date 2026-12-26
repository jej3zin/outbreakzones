extends Node2D
const WorldClock = preload("res://core/world_clock.gd")
const FrameProbe = preload("res://performance/frame_probe.gd")
var _clock = WorldClock.new()
@onready var _status: Label = $HUD/Status

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args in [PackedStringArray(["--oz-menu"]), PackedStringArray(["--oz-outbreak", "--oz-shelter", "--oz-menu"])]:
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
		return
	if "--oz-menu" in args:
		push_error("Conflicting menu arguments")
		get_tree().quit(1)
		return
	if "--oz-shelter-perf" in args and ("--oz-shelter" not in args or DisplayServer.get_name() == "headless"):
		push_error("Shelter performance requires the graphical Shelter profile")
		get_tree().quit(1)
		return
	if "--oz-shelter" in args:
		if "--oz-outbreak" not in args or "--oz-survival" in args or "--oz-outbreak-perf" in args:
			push_error("Shelter requires Outbreak, without Survival or benchmark flags")
			get_tree().quit(1)
			return
		for arg in args:
			if arg.begins_with("--oz-outbreak-save-fixture=") or arg.begins_with("--oz-survival-save-fixture="):
				push_error("Shelter cannot use legacy save fixtures")
				get_tree().quit(1)
				return
	if "--oz-survival" in args and ("--oz-outbreak" not in args or "--oz-outbreak-perf" in args):
		push_error("Survival requires Outbreak without legacy benchmark mode")
		get_tree().quit(1)
		return
	if "--oz-outbreak" in args:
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
