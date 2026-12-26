extends SceneTree
const Scene = preload("res://outbreak/outbreak.tscn")
const Policy = preload("res://presentation/settings_policy.gd")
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
	var store := Store.new(ShelterStore.DIRECTORY,Codec)
	check(store.load_latest().status == "missing","isolated profile")
	change_scene_to_packed(Scene)
	await scene_changed
	var game = current_scene
	var hud = game.get_node_or_null("HUD/SocialContextHUD")
	if hud == null:
		push_error("Social HUD missing")
		quit(1)
		return
	check(not hud.visible and hud.mouse_filter == Control.MOUSE_FILTER_IGNORE and not paused,"context hidden and mouse transparent")
	check(game._shelter_command(KEY_F6,game._player_base_cell()),"F6 uses original community command")
	var view: Dictionary = hud.presentation_snapshot()
	check(hud.visible and view.mode == "community" and not game._outbreak_label.visible,"native community replaces large legacy label")
	check(view.left[0].rows.has("Sem acesso a uma base.") and view.legacy.contains("Previsão 16×16"),"no base projected accurately")
	var before: Dictionary = game.capture_play_state()
	game._refresh_preview()
	check(not before.is_empty() and game.capture_play_state() == before,"read-only refresh preserves complete checkpoint")
	check(not game._inventory_panel.open() and not game._map_panel.open() and not game._journal_panel.open(),"existing modal priorities preserved")
	check(not game._shelter_command(KEY_F8,game._player_base_cell()),"invalid enrollment still refused")
	check(hud.presentation_snapshot().notice.contains("RECUSADO") and not game._community_result.visible,"native refusal feedback replaces legacy notice")
	var tick: int = game._clock.tick_of_day()
	for i in range(4):
		await physics_frame
	check(not paused and game._clock.tick_of_day()>tick,"community live, world clock keeps advancing")
	check(game._shelter_command(KEY_B,game._player_base_cell()),"existing base creation")
	view = hud.presentation_snapshot()
	check(view.left[0].rows[1].contains("8×4") and view.left[1].title.contains("BASE #1"),"real territory and stock")
	check(view.right[0].title == "CULTIVO" and view.right[0].rows[0].contains("Custo"),"real agriculture cost and targeting")
	check(view.notice.contains("OK") and view.notice.contains("Base #1"),"confirmed action feedback")
	check(game._survival.take(1,"food",1),"collect a real food portion")
	for i in range(3):
		game._shelter_command(KEY_7,game._player_base_cell())
	view = hud.presentation_snapshot()
	check(view.left[1].rows[0] == "Comida" and view.left[1].rows[1].contains("Mochila 1"),"selected stock reflects real pack")
	check(game._shelter_command(KEY_8,game._player_base_cell()),"existing deposit command")
	check(hud.presentation_snapshot().left[1].rows[1].contains("Mochila 0   |   Base 1"),"stock UI reflects conserved transfer")
	check(game._shelter_command(KEY_9,game._player_base_cell()),"existing withdrawal command")
	check(hud.presentation_snapshot().left[1].rows[1].contains("Mochila 1   |   Base 0"),"stock UI reflects withdrawal")
	game._unhandled_key_input(key(KEY_F1))
	check(not hud.visible and game._outbreak_label.visible and game._community_result.visible,"F1 preserves legacy panel and result")
	game._unhandled_key_input(key(KEY_F1))
	check(hud.visible and not game._outbreak_label.visible and not game._community_result.visible,"F1 restores native context")
	game._shelter_command(KEY_F6,game._player_base_cell())
	check(not hud.visible and game._industrial_hud.visible,"closing context restores HUD")
	check(game._talk_command(KEY_E),"real nearby NPC selected")
	view = hud.presentation_snapshot()
	check(view.mode == "talk" and view.id == game._escort.contact and view.health == game.simulation().registry.actor_view(view.id).health,"talk displays actual selected NPC")
	check(view.actions.size() == 1 and view.actions[0].contains("Convidar"),"non-member dialogue only valid recruitment option")
	check(game._talk_command(KEY_1),"existing recruitment accepts")
	view = hud.presentation_snapshot()
	check(view.actions.size() == 4 and game._escort.members.has(view.id),"member dialogue exposes existing orders")
	check(game._talk_command(KEY_3) and hud.presentation_snapshot().notice.contains("aguardar"),"existing individual order displayed")
	check(game._group_command(KEY_F2),"existing group opens")
	view = hud.presentation_snapshot()
	check(view.mode == "group" and view.members.size() == 1 and view.limit == 4,"group roster from real membership")
	check(view.members[0].health == game.simulation().registry.actor_view(view.members[0].id).health,"real health and status")
	check(game._group_command(KEY_2) and not hud.presentation_snapshot().members[0].reply.is_empty(),"collective order response shown")
	var frozen: Dictionary = game.capture_play_state()
	game._refresh_preview()
	check(game.capture_play_state() == frozen,"roster rendering does not change state")
	game._group_command(KEY_F2)
	check(not hud.visible and game._industrial_hud.visible,"close group restores HUD")
	var preferences := Policy.current(self)
	preferences.hud = false
	set_meta("oz_settings",preferences)
	game._refresh_preview()
	check(not game._industrial_hud.visible,"HUD setting still respected")
	game._shelter_command(KEY_F6,game._player_base_cell())
	check(hud.visible and not game._industrial_hud.visible,"essential context remains usable with HUD off")
	check(store.load_latest().status == "missing","context panels do not save")
	print("OZ_SOCIAL_CONTEXT: %d/%d PASS" % [passed,passed+failed])
	quit(0 if failed == 0 else 1)
