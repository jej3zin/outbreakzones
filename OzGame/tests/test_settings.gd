extends SceneTree
const Policy = preload("res://presentation/settings_policy.gd")
const PanelScript = preload("res://presentation/settings_panel.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: ", message)
	else:
		failed += 1
		push_error(message)

func _run() -> void:
	var baseline := Policy.defaults()
	_check(Policy.valid(baseline), "valid defaults")
	_check(not FileAccess.file_exists(Policy.PATH) and Policy.read() == baseline, "missing file uses defaults without writes")
	var wrong := baseline.duplicate(true)
	wrong.bindings.move_right = KEY_W
	_check(not Policy.valid(wrong) and Policy.write(wrong) == ERR_INVALID_DATA, "duplicate keys rejected")
	wrong = baseline.duplicate(true)
	wrong.fps = 999
	_check(not Policy.valid(wrong), "unsupported FPS rejected")
	wrong = baseline.duplicate(true)
	wrong.master = "100"
	_check(not Policy.valid(wrong), "invalid type rejected")
	var panel := PanelScript.new()
	root.add_child(panel)
	panel.open(false)
	_check(panel.visible and panel._draft == baseline, "opens with persistent draft")
	panel._select_tab(1)
	panel._set_value(42, "master")
	_check(Policy.current(self) == baseline and not FileAccess.file_exists(Policy.PATH), "draft does not change live state")
	panel._select_tab(2)
	panel._set_binding(0, 3)
	_check(panel._apply_button.disabled, "duplicate binding prevents apply")
	panel._set_binding(7, 3)
	panel._set_value(30, "fps")
	panel._set_value(false, "hud")
	panel._apply()
	_check(Policy.read() == panel._draft and Policy.current(self) == panel._draft, "apply persists preferences")
	_check(Engine.max_fps == 30 and absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.42)) < 0.01, "FPS and master volume applied")
	_check(InputMap.action_get_events("move_right")[0].physical_keycode == KEY_RIGHT, "physical binding applied")
	var saved := Policy.read()
	panel._select_tab(0)
	panel._set_value(false, "fullscreen")
	panel._apply()
	_check(panel._pending and not Policy.current(self).fullscreen and Policy.read() == saved, "display preview does not persist")
	panel._rollback()
	_check(not panel._pending and Policy.current(self) == saved and Policy.read() == saved, "cancel restores previous live settings")
	panel._set_value(false, "fullscreen")
	panel._apply()
	panel._deadline = Time.get_ticks_msec() - 1
	panel._process(0)
	_check(not panel._pending and Policy.current(self) == saved, "timeout restores video")
	panel._set_value(false, "fullscreen")
	panel._apply()
	panel._confirm.hide()
	panel._keep()
	_check(not Policy.read().fullscreen and not panel._pending, "confirmed display setting persists")
	panel._restore_defaults()
	_check(panel._draft == baseline and not Policy.read().fullscreen, "restore defaults only modifies draft")
	panel.hide()
	panel.open(true)
	_check(not panel._draft.fullscreen, "reopening discards unapplied changes")
	panel._set_value(false, "integer_scale")
	panel._apply()
	panel._rollback()
	_check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "gameplay pixel scale restored")
	panel._set_value(true, "fullscreen")
	panel._apply()
	panel.hide()
	_check(not panel._pending and not Policy.current(self).fullscreen, "closing preview rolls back")
	_check(Policy.write(baseline, "user://missing-directory/test.cfg") != OK, "write failure reported")
	var malformed := ConfigFile.new()
	malformed.set_value("settings", "version", 2)
	malformed.set_value("settings", "preferences", saved)
	malformed.save("user://invalid-settings.cfg")
	_check(Policy.read("user://invalid-settings.cfg") == baseline, "unsupported schema safely defaults")
	var other := Policy.read()
	other.bindings.move_up = KEY_DOWN
	_check(Policy.read().bindings.move_up == KEY_W, "loaded dictionaries do not alias")
	panel.queue_free()
	await process_frame
	print("OZ_SETTINGS: %d/%d PASS" % [passed, passed + failed])
	quit(0 if failed == 0 else 1)
