extends SceneTree
const Daylight = preload("res://world/daylight.gd")
const World = preload("res://world/world.tscn")
const WorldClock = preload("res://core/world_clock.gd")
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
	check(Daylight.ambient_at(0).is_equal_approx(Daylight.NIGHT), "midnight")
	check(Daylight.ambient_at(18000).is_equal_approx(Daylight.NIGHT), "dawn start")
	check(Daylight.ambient_at(21600).is_equal_approx(Daylight.WARM), "sunrise")
	check(Daylight.ambient_at(28800).is_equal_approx(Daylight.DAY), "day start")
	check(Daylight.ambient_at(43200).is_equal_approx(Daylight.DAY), "noon")
	check(Daylight.ambient_at(64800).is_equal_approx(Daylight.DAY), "dusk start")
	check(Daylight.ambient_at(68400).is_equal_approx(Daylight.WARM), "sunset")
	check(Daylight.ambient_at(75600).is_equal_approx(Daylight.NIGHT), "night start")
	check(Daylight.ambient_at(-1).is_equal_approx(Daylight.ambient_at(86399)), "negative wrap")
	check(Daylight.ambient_at(86400).is_equal_approx(Daylight.ambient_at(0)), "midnight continuity")
	check(Daylight.ambient_at(19800).is_equal_approx(Daylight.NIGHT.lerp(Daylight.WARM, 0.5)), "dawn interpolation")
	check(Daylight.ambient_at(72000).is_equal_approx(Daylight.WARM.lerp(Daylight.NIGHT, 0.5)), "dusk interpolation")
	check(Daylight.phase_at(0) == "Noite" and Daylight.phase_at(18000) == "Amanhecer", "morning phases")
	check(Daylight.phase_at(28800) == "Dia" and Daylight.phase_at(64800) == "Entardecer" and Daylight.phase_at(75600) == "Noite", "evening phases")
	var continuous := true
	for boundary in [18000, 21600, 28800, 64800, 68400, 75600, 86400]:
		var a: Color = Daylight.ambient_at(boundary - 1)
		var b: Color = Daylight.ambient_at(boundary)
		if absf(a.r - b.r) > 0.001 or absf(a.g - b.g) > 0.001 or absf(a.b - b.b) > 0.001:
			continuous = false
	check(continuous, "no abrupt color jump at phase boundaries")
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	var light: CanvasModulate = world.get_node("Daylight")
	var clock = world.get("_clock")
	check(clock.second_of_day() >= 28800 and clock.second_of_day() < 28900, "daytime initial preview")
	check(light.color.is_equal_approx(Daylight.DAY), "scene daytime ambient")
	var hud: CanvasLayer = world.get_node("HUD")
	check(hud.layer > 0, "HUD separate from world canvas")
	check(clock.restore({"schema": 1, "day_index": 0, "tick_of_day": 99000}), "restore night fixture")
	await physics_frame
	await physics_frame
	check(light.color.is_equal_approx(Daylight.NIGHT), "clock drives scene night")
	check("Noite" in world.get("_status").text, "HUD reports night phase")
	clock.set_paused(true)
	var tick: int = clock.tick_of_day()
	await physics_frame
	await physics_frame
	check(clock.tick_of_day() == tick and light.color.is_equal_approx(Daylight.NIGHT), "paused clock freezes lighting")
	clock.set_paused(false)
	check(clock.restore({"schema": 1, "day_index": 0, "tick_of_day": WorldClock.TICKS_PER_DAY - 1}), "rollover fixture")
	await physics_frame
	await physics_frame
	check(clock.day_index() == 1 and light.color.is_equal_approx(Daylight.NIGHT), "day rollover keeps light continuous")
	world.queue_free()
	await process_frame
	print("OZ_DAYLIGHT_TESTS: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("OZ_DAYLIGHT_PASS")
	quit(0 if failures == 0 else 1)
