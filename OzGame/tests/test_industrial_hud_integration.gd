extends SceneTree
## Run with --headless --script ... -- --oz-shelter --oz-hud-test
const Scene = preload("res://outbreak/outbreak.tscn")
var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = Scene.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var hud = scene.get_node_or_null("HUD/IndustrialHUD")
	check(hud != null,"HUD instantiation")
	if hud == null:
		quit(1)
		return
	check(hud.visible and not scene.get_node("HUD/OutbreakStatus").visible,"legacy overlay hidden")
	check(not scene.get_node("HUD/Status").visible and not scene.get_node("HUD/Location").visible,"legacy panels hidden")
	var view: Dictionary = hud.presentation_snapshot()
	check(view["health"]==100 and view["hour"]=="08:00","authoritative initial values")
	check(view["counts"]==[0,0,0] and view["weapon"]=={"kind":"unarmed"},"real empty inventory")
	var before: Dictionary = scene.capture_play_state()
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F1
	event.pressed = true
	scene._unhandled_key_input(event)
	check(not hud.visible and scene.get_node("HUD/OutbreakStatus").visible,"F1 legacy")
	check(scene.capture_play_state()==before and not before.is_empty(),"F1 no state change")
	scene._unhandled_key_input(event)
	check(hud.visible and not scene.get_node("HUD/OutbreakStatus").visible,"F1 restores")
	scene._community_open = true
	scene._refresh_preview()
	check(not hud.visible and not scene.get_node("HUD/OutbreakStatus").visible and scene.get_node("HUD/SocialContextHUD").visible,"native community remains accessible")
	scene._community_open = false
	scene._refresh_preview()
	check(hud.visible,"exit community restores HUD")
	await process_frame
	print("OZ_INDUSTRIAL_HUD_INTEGRATION: ",checks-failures,"/",checks," PASS")
	quit(0 if failures==0 else 1)
