extends SceneTree
const Data = preload("res://presentation/journal_data.gd")
const Scene = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const ShelterStore = preload("res://shelter/treatment_store.gd")
const Codec = preload("res://shelter/scout_report_codec.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ",label)
	else:
		failed += 1
		push_error(label)

func key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func _run() -> void:
	var data = Data.new()
	var goals := Data.goals({})
	check(goals.size() == 6 and goals.all(func(row: Dictionary): return not row.done),"six optional goals initially unmet")
	goals = Data.goals({"counts":{"food_fresh":1,"food":2,"water":1,"bandage":1},"base":true,"group":1,"regions":2})
	check(goals.all(func(row: Dictionary): return row.done) and goals[0].detail == "3 porções na carga","all goals derive from current facts")
	goals = Data.goals({"counts":{"food":0},"base":false,"group":0,"regions":1})
	check(not goals[0].done and not goals[3].done,"goals are dynamic, not permanent achievements")
	check(not data.record("unknown","date"),"unknown event rejected")
	for i in range(Data.MAX_EVENTS+5):
		data.record("collect",str(i))
	check(data.events().size() == Data.MAX_EVENTS and data.events()[0].stamp == "5","bounded FIFO event history")
	check(not data.add_note("   ","date") and not data.add_note("a".repeat(Data.MAX_NOTE_LENGTH+1),"date"),"notes reject blank and oversized")
	check(data.add_note("  procurar água  ","date") and data.notes()[0].text == "procurar água","note trimmed and saved in session")
	var copy: Array = data.notes()
	copy[0].text = "changed"
	check(data.notes()[0].text == "procurar água","note projection is not mutable authority")
	for i in range(Data.MAX_NOTES-1):
		data.add_note("nota "+str(i),"date")
	check(data.notes().size() == Data.MAX_NOTES and not data.add_note("extra","date"),"bounded notes without silent eviction")
	check(data.remove_note(1) and not data.remove_note(1) and data.notes().size() == Data.MAX_NOTES-1,"explicit note deletion")
	data.reset()
	check(data.events().is_empty() and data.notes().is_empty(),"session reset clears both")
	var store := Store.new(ShelterStore.DIRECTORY,Codec)
	check(store.load_latest().status == "missing","isolated data")
	change_scene_to_packed(Scene)
	await scene_changed
	var game = current_scene
	var panel = game._journal_panel
	if panel == null:
		push_error("Journal missing")
		quit(1)
		return
	check(not panel.is_open() and not paused,"journal initially hidden")
	game._community_open = true
	check(not panel.open(),"F3 remains community command")
	game._community_open = false
	game._escort.contact = 2
	check(not panel.open(),"conversation priority")
	game._escort.contact = 0
	game._escort.panel = true
	check(not panel.open(),"group priority")
	game._escort.panel = false
	game._pending_save_action = "save"
	check(not panel.open(),"pending save prevents journal")
	game._pending_save_action = ""
	check(game._inventory_panel.open() and not panel.open(),"inventory has modal priority")
	game._inventory_panel.close()
	check(game._map_panel.open() and not panel.open(),"map has modal priority")
	game._map_panel.close()
	panel._input(key(KEY_F3))
	check(panel.is_open() and paused and panel._current_tab == 0,"F3 opens optional goals")
	check(panel._status.stamp.contains("01 de Abril") and panel._status.regions == 1,"real calendar and cartography")
	var before: Dictionary = game.capture_play_state()
	for i in range(5):
		await physics_frame
	check(not before.is_empty() and game.capture_play_state() == before,"journal pauses without simulation mutation")
	check(not game._pause_menu.open() and not game._map_panel.open() and not game._inventory_panel.open(),"other overlays cannot stack")
	panel._select_tab(2)
	panel._add_note()
	check(panel._data.notes().is_empty(),"blank note refused by UI")
	panel._note_input.text = "[b]Anotar rota[/b]"
	panel._add_note()
	check(panel._data.notes()[0].text == "[b]Anotar rota[/b]" and panel._rows.size() == 1,"note stores literal text")
	panel._select_row(0)
	check(panel._detail.text.contains("[b]Anotar rota[/b]") and not panel._delete_button.disabled,"note selection details")
	panel._delete_note()
	check(panel._data.notes().is_empty(),"delete selected note via UI")
	panel._note_input.text = "Separar água"
	panel._add_note()
	panel._input(key(KEY_ESCAPE))
	check(not paused and not panel.is_open(),"Escape closes the journal")
	check(panel.open() and panel._data.notes().size() == 1,"note survives reopening during session")
	panel.close()
	var actors: RefCounted = game.simulation().registry
	var pos: Vector2i = actors.actor_view(1).pixel
	while pos != Vector2i(32,32):
		var delta := Vector2i(32,32)-pos
		pos += Vector2i(clampi(delta.x,-8,8),clampi(delta.y,-8,8))
		if not actors.sync_player_position(pos,0):
			push_error("Could not reach source")
			quit(1)
			return
		game._player.position = Vector2(pos)
	check(game._survival_command(KEY_G),"existing collection command succeeds")
	check(panel._data.events().size() == 1 and panel._data.events()[0].text == Data.EVENTS.collect,"successful collection generates real event")
	check(not game._survival_command(KEY_3) and panel._data.events().size() == 1,"failed command does not generate event")
	check(game._shelter_command(KEY_B,game._player_base_cell()),"real base claim")
	check(panel._data.events()[-1].text == Data.EVENTS.base and game.journal_status_view().base,"real base logged and current goal")
	check(panel.open(),"open updated goal dashboard")
	goals = Data.goals(panel._status)
	check(goals[0].done and goals[1].done and goals[2].done and goals[3].done,"resource and base goals read actual state")
	panel._select_tab(1)
	check(panel._rows.size() == 2 and panel._rows[0].text == Data.EVENTS.base,"event history newest first")
	panel.close()
	check(game.restore_play_state(before),"existing checkpoint restores")
	check(panel._data.notes().is_empty() and panel._data.events().size() == 1 and panel._data.events()[0].text == Data.EVENTS.load,"load clears future notes/history and records confirmed load")
	check(not game.journal_status_view().base and game.journal_status_view().counts.is_empty(),"objectives reflect restored world")
	check(store.load_latest().status == "missing","journal never writes checkpoints")
	print("OZ_JOURNAL: %d/%d PASS" % [passed,passed+failed])
	quit(0 if failed == 0 else 1)
