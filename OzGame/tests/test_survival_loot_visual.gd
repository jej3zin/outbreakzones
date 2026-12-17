extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Visual = preload("res://survival/loot_visual.gd")
const Layout = preload("res://world/building_layout.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(not scene.has_node("Actors/SurvivalLoot_1"),"legacy unaffected")
	check(scene._enable_survival(),"enable")
	for key in Visual.ICONS:
		var texture: Texture2D = Visual.ICONS[key]
		check(texture.get_size() == Vector2(32,32),"texture size " + key)
	var first = scene.get_node("Actors/SurvivalLoot_1")
	var second = scene.get_node("Actors/SurvivalLoot_2")
	check(first.position == Vector2(32,32) and second.position == Vector2(64,32),"real anchors")
	check(first.visible_items() == ["food","water","bandage"] and second.visible_items() == ["cloth","wood","scrap"],"real stock only")
	var saved: Dictionary = scene.capture_play_state()
	var survival = scene.get("_survival")
	var view: Array[Dictionary] = survival.visual_sources(0)
	view[0]["counts"]["food"] = 999
	check(scene.capture_play_state() == saved,"detached projection")
	check(scene._survival_command(KEY_G),"collect")
	check(first.visible_items() == ["food","water","bandage"],"partial stock remains")
	check(scene._survival_command(KEY_G) and scene._survival_command(KEY_G),"deplete")
	check(not scene.has_node("Actors/SurvivalLoot_1") and scene.has_node("Actors/SurvivalLoot_2"),"empty source removed")
	check(scene.restore_play_state(saved),"restore original stock")
	body.set_physics_process(false)
	check(scene.has_node("Actors/SurvivalLoot_1") and scene.get_node("Actors/SurvivalLoot_1").visible_items() == ["food","water","bandage"],"visual restored from save")
	var upper: Dictionary = saved.duplicate(true)
	var position := Vector2(Layout.descriptor(Vector2i.ZERO)["origin"]) + Vector2(148,116)
	upper["play"]["player"]["position"] = position
	for section in [upper["play"]["registry"],upper["survival"]["registry"]]:
		section["entities"][0]["pixel"] = Vector2i(position)
		section["entities"][0]["floor"] = 1
	check(scene.restore_play_state(upper),"upper floor restore")
	body.set_physics_process(false)
	check(not scene.has_node("Actors/SurvivalLoot_1") and not scene.has_node("Actors/SurvivalLoot_2"),"floor isolation")
	check(scene.restore_play_state(saved),"ground restore")
	body.set_physics_process(false)
	check(scene.has_node("Actors/SurvivalLoot_1") and scene.has_node("Actors/SurvivalLoot_2"),"both ground markers restored")
	scene.queue_free()
	await process_frame
	print("OZ_SURVIVAL_LOOT_VISUAL_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SURVIVAL_LOOT_VISUAL_PASS")
	quit(0 if failures == 0 else 1)
