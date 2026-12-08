extends SceneTree
const Climate = preload("res://world/climate.gd")
const Calendar = preload("res://world/calendar.gd")
const Terrain = preload("res://world/terrain.gd")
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
	check(Calendar.MONTHS_PER_YEAR == 13 and Calendar.DAYS_PER_MONTH == 28 and Calendar.YEAR_DAYS == 365, "calendar contract")
	var correct := true
	for month in range(1,14):
		for day in range(1,29):
			var date := Calendar.date_at((month - 1) * 28 + day - 1)
			if date["year"] != 1 or date["month"] != month or date["day"] != day or date["neutral"] or date["week"] != floori(float(day - 1) / 7.0) + 1 or date["weekday"] != posmod(day - 1,7) + 1:
				correct = false
	check(correct, "all 364 regular dates")
	var neutral := Calendar.date_at(364)
	check(neutral["neutral"] and neutral["month"] == 0 and neutral["day"] == 0 and neutral["week"] == 0 and neutral["weekday"] == 0, "neutral day outside months and weeks")
	check(Calendar.date_at(365) == {"version":1,"year":2,"month":1,"day":1,"week":1,"weekday":1,"neutral":false}, "new year restarts week")
	var expected_names := ["Abril", "Maio", "Junho", "Sol", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro", "Janeiro", "Fevereiro", "Março"]
	check(Calendar.MONTH_NAMES == expected_names and Calendar.SOL_MONTH == 4, "official month order")
	for index in range(expected_names.size()):
		check(Calendar.label_at(index * 28) == "Ano 1 | 01 de %s" % expected_names[index], "first day " + expected_names[index])
		check(Calendar.label_at(index * 28 + 27) == "Ano 1 | 28 de %s" % expected_names[index], "last day " + expected_names[index])
	check(Calendar.label_at(83) == "Ano 1 | 28 de Junho" and Calendar.label_at(84) == "Ano 1 | 01 de Sol", "June to Sol")
	check(Calendar.label_at(111) == "Ano 1 | 28 de Sol" and Calendar.label_at(112) == "Ano 1 | 01 de Julho", "Sol to July")
	check(Calendar.label_at(363) == "Ano 1 | 28 de Março" and Calendar.label_at(364) == "Ano 1 | Dia de Ano" and Calendar.label_at(365) == "Ano 2 | 01 de Abril", "year ending and rollover")
	check(Calendar.label_at(364) == "Ano 1 | Dia de Ano" and Calendar.NEUTRAL_ALIAS == "Dia Branco", "neutral label and alias")
	check(Calendar.season_at(365) == Calendar.Season.SPRING, "new year begins in spring")
	check(Climate.season_at(0) == Climate.Season.SPRING, "year start")
	check(Climate.season_at(90) == Climate.Season.SPRING and Climate.season_at(91) == Climate.Season.SUMMER, "summer boundary")
	check(Climate.season_at(181) == Climate.Season.SUMMER and Climate.season_at(182) == Climate.Season.AUTUMN, "autumn boundary")
	check(Climate.season_at(272) == Climate.Season.AUTUMN and Climate.season_at(273) == Climate.Season.WINTER, "winter boundary")
	check(Climate.season_at(364) == Climate.Season.WINTER and Climate.season_at(365) == Climate.Season.SPRING, "year wrap")
	check(Climate.slot_at(0,14399) == 0 and Climate.slot_at(0,14400) == 1, "four-hour slots")
	check(Climate.slot_at(0,86399) == 5 and Climate.slot_at(1,0) == 6, "midnight slot")
	check(Climate.sample(23,0,2701) == Climate.sample(23,14399,2701), "stable within slot")
	var seen: Dictionary = {}
	var varied_seed := false
	var valid := true
	var rain_day: int = -1
	var rain_slot: int = -1
	for day in range(365):
		for slot in range(6):
			var second := slot * Climate.SLOT_SECONDS
			var sample: Dictionary = Climate.sample(day,second,Terrain.SEED)
			seen[sample["weather"]] = true
			if sample != Climate.sample(day,second,Terrain.SEED + 1):
				varied_seed = true
			if sample["weather"] < 0 or sample["weather"] > 3 or sample["temperature_c"] < -10 or sample["temperature_c"] > 45:
				valid = false
			if rain_day < 0 and sample["weather"] == Climate.Weather.RAIN:
				rain_day = day
				rain_slot = slot
	check(seen.size() == 4, "all weather types reachable")
	check(varied_seed, "seed affects climate")
	check(valid, "bounded sample domain")
	check(rain_day >= 0, "rain fixture available")
	check(Climate.sample(100,43200,2701) == Climate.sample(100,43200,2701), "determinism")
	check(Climate.sample(WorldClock.MAX_DAY_INDEX,86399,Terrain.SEED)["model"] == Climate.MODEL_VERSION, "clock upper bound")
	var world: Node2D = World.instantiate()
	root.add_child(world)
	await process_frame
	var clock = world.get("_clock")
	var effects: Node2D = world.get_node("Weather/Effects")
	var player: CharacterBody2D = world.get_node("Actors/Player")
	var hud: CanvasLayer = world.get_node("HUD")
	check(hud.layer > world.get_node("Weather").layer, "HUD above weather")
	check("Ano 1 | 01 de Abril" in world.get("_status").text, "calendar in HUD")
	check(effects.current_weather() == Climate.sample(clock.day_index(),clock.second_of_day(),Terrain.SEED)["weather"], "clock climate integration")
	check(clock.restore({"schema":1,"day_index":rain_day,"tick_of_day":rain_slot * 18000 + 100}), "rain clock fixture")
	await physics_frame
	await physics_frame
	check(effects.current_weather() == Climate.Weather.RAIN and effects.is_outside(), "rain outdoors")
	player.position = Vector2(208,224)
	await physics_frame
	await physics_frame
	check(not effects.is_outside(), "no rain or fog indoors")
	check(effects.current_weather() == Climate.Weather.RAIN, "outdoor climate persists indoors")
	player.position = Vector2(16,16)
	await physics_frame
	await physics_frame
	check(effects.is_outside(), "weather returns outdoors")
	clock.set_paused(true)
	var step: int = effects.animation_step()
	for i in range(6):
		await physics_frame
	check(effects.animation_step() == step, "pause freezes rain animation")
	check("Chuva" in world.get("_status").text, "HUD reports rain")
	world.queue_free()
	await process_frame
	print("OZ_CLIMATE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_CLIMATE_PASS")
	quit(0 if failures == 0 else 1)
