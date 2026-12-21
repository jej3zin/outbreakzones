extends SceneTree
const AutoResidentCodec = preload("res://shelter/auto_resident_codec.gd")
const NpcCodec = preload("res://shelter/npc_codec.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/community_codec.gd")
const Checkpoint = preload("res://shelter/treatment_checkpoint.gd")
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	call_deferred("_run")

func walk_to(scene: Node,target: Vector2i) -> bool:
	var actors: RefCounted = scene.simulation().registry
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(256):
		if pixel == target:
			return true
		var delta := target-pixel
		if delta.x != 0:
			pixel.x += clampi(delta.x,-8,8)
		else:
			pixel.y += clampi(delta.y,-8,8)
		if not actors.sync_player_position(pixel,0):
			return false
		body.position = Vector2(pixel)
	return false

func queue_key(scene: Node,key: int) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	scene._unhandled_key_input(event)
	var pending: Dictionary = scene.get("_shelter_pending")
	return pending.get("key") == key

# Isolated historical paid collector on a complete wet day. The reserve is
# earned by the actual midnight scheduler before the scene is restored.
func wet_state() -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	if not clock.restore({"schema":1,"day_index":15,"tick_of_day":Clock.TICKS_PER_DAY-1}) or not actors.configure([120,120,120,120],10000,2701) or not actors.configure_combat(12,20,10,6) or actors.spawn_at(Vector2i(64,32)) != 1 or not actors.bind_player(1) or not actors.sync_active(Vector2i.ZERO):
		return {}
	if not regions.configure(actors,50,40,30,80) or not controller.configure(actors,120,120,12,120) or not sim.configure(clock,actors,regions,controller) or not site.configure(actors) or not sim.attach_shelter(site) or not bases.configure(actors) or bases.create_base(Rect2i(0,0,4,4)) != 1:
		return {}
	var survival: RefCounted = Policy.build(clock,actors,Policy.TREATMENT_VERSION)
	if survival == null or not survival.take(2,"wood",4) or not survival.take(2,"cloth",1):
		return {}
	for p in [Vector2i(64,80),Vector2i(96,80)]:
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		while pixel != p:
			var delta: Vector2i = p-pixel
			pixel += Vector2i(clampi(delta.x,-8,8),0) if delta.x != 0 else Vector2i(0,clampi(delta.y,-8,8))
			if not actors.sync_player_position(pixel,0):
				return {}
	if not survival.take(3,"stone",2):
		return {}
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	if upkeep == null or not sim.attach_maintenance(upkeep,survival) or not survival.transfer_base_stock(1,"wood",4,true) or not survival.transfer_base_stock(1,"cloth",1,true) or not survival.transfer_base_stock(1,"stone",2,true):
		return {}
	var grid: RefCounted = survival.create_power(bases)
	var farm: RefCounted = survival.create_agriculture(bases,site)
	if grid == null or farm == null or not sim.attach_power(grid,survival) or not sim.attach_agriculture(farm,survival) or not survival.install_rain_collector(1):
		return {}
	var prior: Dictionary = farm.snapshot()
	prior["collectors"][0]["installed_day"] = 11
	if not farm.restore(prior) or not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false):
		return {}
	return Checkpoint.capture(sim,survival,site,bases,upkeep,grid,farm,{"id":1,"position":Vector2(96,80),"zoom":2})

func centered_routine_checks() -> void:
	var actors = Registry.new()
	var bases = Bases.new()
	var sim = Simulation.new()
	var start := Vector2i(5,-3)
	var compact := Bases.centered(start,Vector2i(8,4))
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(start*32) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"negative quadrant setup")
	check(bases.configure(actors) and bases.create_base(compact) == 1 and bases.expand_community(1),"expand at screenshot position")
	check(bases.base_view(1)["bounds"] == Rect2i(-3,-11,16,16) and bases.base_at(Vector3i(5,1,0)) == 1,"expand across street in both directions")
	var edge := Bases.centered(Vector2i(28,0),Vector2i(8,4))
	check(Bases.valid_bounds(edge) and not Bases.valid_bounds(Bases.expansion(edge)),"no silent shift at world edge")
	sim.registry = actors
	sim.clock = Clock.new()
	var walker: int = actors.spawn_at(Vector2i(64,32))
	var scout: int = actors.spawn_at(Vector2i(112,32))
	var entered := false
	for tick in range(180):
		var old: Vector2i = actors.actor_view(walker)["pixel"]
		sim._shelter_routine(walker,old,Vector2i.ZERO)
		sim._shelter_routine(scout,actors.actor_view(scout)["pixel"],Vector2i.ZERO)
		var now: Vector2i = actors.actor_view(walker)["pixel"]
		if not Simulation.Movement.can_step(old,now-old,0):
			check(false,"no shortcut through walls")
			break
		if Simulation.Layout.inside(Vector2(now-Simulation.Layout.OFFSET)):
			entered = true
			break
	check(entered,"shelter seeker enters through south door")
	check(actors.actor_view(scout)["pixel"] != Vector2i(112,32),"scout leaves fixed road waypoint")

const EscortCodec = preload("res://shelter/companion_codec.gd")
const Escort = preload("res://shelter/companion.gd")

func talk_key(scene: Node,key: int) -> void:
	check(queue_key(scene,key),"queued interaction %d" % key)
	scene._physics_process(0.0)

func companion_checks() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"start C02")
	var directory := ProjectSettings.globalize_path("user://oz-c02-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,NpcCodec)
	scene.set("_outbreak_store",store)
	var actors: RefCounted = scene.simulation().registry
	var escort: RefCounted = scene.get("_escort")
	check(walk_to(scene,Vector2i(108,32)),"contact on road")
	talk_key(scene,KEY_E)
	check(escort.contact == 4 and scene.get_node("SelectedCivilian").visible,"nearest civil")
	talk_key(scene,KEY_1)
	check(escort.worker == 0 and escort.notice.contains("confio") and scene.capture_play_state()["world"]["schema"] == 16,"provisional refusal, no state mutation")
	talk_key(scene,KEY_TAB)
	check(escort.contact == 5,"cycle nearby civilians")
	talk_key(scene,KEY_1)
	check(escort.worker == 5 and escort.mode == Escort.Mode.FOLLOW,"voluntary recruitment outside base")
	talk_key(scene,KEY_4)
	check(escort.mode == Escort.Mode.FOLLOW and escort.notice.contains("base"),"return requires an existing base")
	talk_key(scene,KEY_E)
	check(walk_to(scene,Vector2i(208,32)),"player leads escort")
	for i in range(20):
		scene._physics_process(0.0)
	var at: Vector2i = actors.actor_view(5)["pixel"]
	check(at.x > 130 and at.x < 208,"escort follows without teleport")
	talk_key(scene,KEY_E)
	talk_key(scene,KEY_3)
	check(escort.worker == 5 and escort.mode == Escort.Mode.WAIT,"wait accepted")
	for i in range(12):
		scene._physics_process(0.0)
	check(at == actors.actor_view(5)["pixel"],"no drift while waiting")
	var saved: Dictionary = scene.capture_play_state()
	scene._handle_save_action("save")
	check(saved.get("schema") == 20 and saved["world"].get("schema") == 18 and store.load_latest().get("state") == saved,"F5 persists agreement")
	var bad := saved.duplicate(true)
	bad["world"]["worker"] = 1
	check(not scene.restore_play_state(bad) and NpcCodec.encode(bad,1).is_empty(),"reject player as companion")
	var encoded := NpcCodec.encode(saved,1)
	if not encoded.is_empty():
		encoded[12] ^= 1
		check(NpcCodec.decode(encoded,1)["status"] == "corrupt","reject corrupt record")
	talk_key(scene,KEY_2)
	check(escort.mode == Escort.Mode.FOLLOW,"resume")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	escort = scene.get("_escort")
	actors = scene.simulation().registry
	check(escort.worker == 5 and escort.mode == Escort.Mode.WAIT and escort.contact == 0,"F9 restores order without stale conversation")
	check(scene._base_command(KEY_B),"create return destination")
	talk_key(scene,KEY_E)
	talk_key(scene,KEY_2)
	talk_key(scene,KEY_E)
	check(walk_to(scene,Vector2i(336,32)),"lead outside")
	for i in range(50):
		scene._physics_process(0.0)
	check(not scene.get("_bases").worker_inside(1,5),"escort leaves by walking")
	talk_key(scene,KEY_E)
	talk_key(scene,KEY_4)
	check(escort.mode == Escort.Mode.RETURN and escort.destination == 1,"return command")
	for i in range(32):
		scene._physics_process(0.0)
	check(escort.mode == Escort.Mode.WAIT and scene.get("_bases").worker_inside(1,5),"arrive and wait")
	check(walk_to(scene,Vector2i(244,32)),"meet at base")
	if escort.contact == 0:
		talk_key(scene,KEY_E)
	talk_key(scene,KEY_5)
	check(escort.worker == 0 and escort.mode == Escort.Mode.FREE,"dismiss")
	scene._handle_save_action("save")
	check(store.load_latest().get("generation") == 2 and store.load_latest()["state"]["world"].get("worker") == 0,"dismissal does not downgrade save")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)

func companion_boundary_checks() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"C02 boundary scene")
	var actors: RefCounted = scene.simulation().registry
	var escort: RefCounted = scene.get("_escort")
	body.position = Vector2(256,224)
	check(not queue_key(scene,KEY_E) and scene.get("_pending_save_action") == "stairs","stairs keep E priority")
	scene.set("_pending_save_action","")
	body.position = Vector2(actors.actor_view(1)["pixel"])
	check(walk_to(scene,Vector2i(160,80)),"walk to community")
	talk_key(scene,KEY_E)
	talk_key(scene,KEY_1)
	var id: int = escort.worker
	check(id == 6,"accept nearest resident")
	talk_key(scene,KEY_F6)
	talk_key(scene,KEY_B)
	talk_key(scene,KEY_F7)
	talk_key(scene,KEY_F8)
	var farm: RefCounted = scene.get("_agriculture")
	var bases: RefCounted = scene.get("_bases")
	check(farm.planting_orders().member_base(id) == 1,"recruit becomes permanent member through F8")
	var plot := Vector3i(10,3,0)
	check(scene._shelter_command(scene.EXPAND_BASE,plot) and scene._shelter_command(KEY_F10,plot),"escort receives planting job")
	escort.advance(actors,bases,farm,scene.get("_shelter"))
	check(escort.status == "em tarefa","job takes priority over following")
	check(scene._shelter_command(KEY_BACKSPACE,plot),"cancel job to free escort")
	var before: Vector2i = actors.actor_view(id)["pixel"]
	actors.set_threat(id,true)
	escort.advance(actors,bases,farm,scene.get("_shelter"))
	check(escort.status == "em fuga" and actors.actor_view(id)["pixel"] == before,"flight takes priority")
	actors.set_threat(id,false)
	var combined: Dictionary = scene.capture_play_state()
	var raw := AutoResidentCodec.encode(combined,3)
	check(not raw.is_empty() and AutoResidentCodec.decode(raw,3).get("state") == combined,"community and escort round trip")
	check(Codec.decode(raw,3).get("status") == "incompatible","old client rejects newer generation")
	check(actors.mark_dead(id),"death fixture")
	escort.advance(actors,bases,farm,scene.get("_shelter"))
	check(escort.worker == 0,"death releases companion slot")
	scene.queue_free()
	await process_frame

const GroupCodec = preload("res://shelter/group_codec.gd")

func group_checks() -> void:
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"C02b start")
	var directory := ProjectSettings.globalize_path("user://oz-c02b-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,NpcCodec)
	scene.set("_outbreak_store",store)
	var actors: RefCounted = scene.simulation().registry
	var group: RefCounted = scene.get("_escort")
	check(walk_to(scene,Vector2i(152,32)) and scene._base_command(KEY_B),"create group home")
	talk_key(scene,KEY_E)
	talk_key(scene,KEY_1)
	var single: Dictionary = scene.capture_play_state()
	check(single.get("schema") == 20 and single["world"].get("schema") == 18 and GroupCodec.restore(single["world"])["escort"].members.size() == 1,"load old escort")
	for expected in [7,8,9]:
		talk_key(scene,KEY_TAB)
		check(group.contact == expected,"cycle to next recruit")
		talk_key(scene,KEY_1)
	check(group.members.keys() == [6,7,8,9],"four unique recruits")
	talk_key(scene,KEY_TAB)
	talk_key(scene,KEY_1)
	check(group.members.size() == 4 and group.notice.contains("cheio"),"limit enforced")
	talk_key(scene,KEY_F2)
	check(group.panel and not group.contact,"leadership panel")
	var hud: Label = scene.get_node("HUD/OutbreakStatus")
	check(hud.text.contains("4/4") and hud.position.x+hud.get_minimum_size().x <= scene.get_viewport().get_visible_rect().size.x and hud.position.y+hud.get_minimum_size().y < 258,"group HUD fits")
	talk_key(scene,KEY_3)
	check(group.replies.size() == 4 and group.members[7].mode == Escort.Mode.WAIT,"collective wait")
	check(actors.set_threat(7,true),"force threat")
	check(scene._group_command(KEY_2) and group.members[7].mode == Escort.Mode.WAIT and group.members[6].mode == Escort.Mode.FOLLOW,"individual safety overrides leader")
	check(actors.set_threat(7,false),"clear threat")
	var saved: Dictionary = scene.capture_play_state()
	check(saved.get("schema") == 20 and saved["world"].get("schema") == 19,"group schema")
	scene._handle_save_action("save")
	check(store.load_latest().get("state") == saved,"save mixed orders")
	var raw := NpcCodec.encode(saved,1)
	check(not raw.is_empty() and EscortCodec.decode(raw,1).get("status") == "incompatible","older reader rejects group")
	if not raw.is_empty():
		raw[16] ^= 1
		check(NpcCodec.decode(raw,1)["status"] == "corrupt","bad digest rejected")
	for mutation in ["duplicate","player","base","mode","excess"]:
		var bad := saved.duplicate(true)
		match mutation:
			"duplicate": bad["world"]["group"][1]["worker"] = 6
			"player": bad["world"]["group"][0]["worker"] = 1
			"base": bad["world"]["group"][0]["base"] = 999
			"mode": bad["world"]["group"][1]["mode"] = 42
			"excess": bad["world"]["group"].append(bad["world"]["group"][0])
		check(not scene.restore_play_state(bad) and scene.capture_play_state() == saved,"atomic rejection "+mutation)
	scene._handle_save_action("load")
	body.set_physics_process(false)
	group = scene.get("_escort")
	actors = scene.simulation().registry
	check(not group.panel and group.members.size() == 4 and group.members[7].mode == Escort.Mode.WAIT and group.members[8].mode == Escort.Mode.FOLLOW,"load mixed orders")
	talk_key(scene,KEY_F2)
	talk_key(scene,KEY_2)
	for i in range(48):
		scene._physics_process(0.0)
	var positions := {}
	for id in group.members:
		positions[actors.actor_view(id)["pixel"]] = true
	check(positions.size() == 4,"distinct formation slots")
	var snapshot: Dictionary = actors.snapshot()
	snapshot["entities"][8]["health"] = 40
	var wounded = Registry.new()
	check(wounded.configure(snapshot["durations"],snapshot["chance"],snapshot["seed"]) and wounded.configure_combat(12,20,10,60) and wounded.restore(snapshot),"wounded fixture")
	check(group._formation(wounded,scene.get("_agriculture")).front() == 9,"protect wounded in closest slot")
	talk_key(scene,KEY_3)
	check(walk_to(scene,Vector2i(456,32)),"move beyond voice")
	check(not scene._group_command(KEY_2) and group.members[6].mode == Escort.Mode.WAIT,"distant command refused")
	check(walk_to(scene,Vector2i(222,32)),"move within voice")
	talk_key(scene,KEY_6)
	var rally_state: Dictionary = scene.capture_play_state()
	check(group.rally.size() == 4 and NpcCodec.restore(rally_state)["escort"].rally.size() == 4,"rally intent restored")
	for i in range(75):
		scene._physics_process(0.0)
	check(group.rally.is_empty() and group.members[9].mode == Escort.Mode.WAIT,"regroup then wait")
	talk_key(scene,KEY_4)
	for i in range(65):
		scene._physics_process(0.0)
	check(group.members[6].mode == Escort.Mode.WAIT and scene.get("_bases").worker_inside(1,6),"return to base")
	check(actors.mark_dead(7),"remove one member")
	scene._physics_process(0.0)
	check(group.members.size() == 3 and not group.members.has(7),"death releases one slot")
	check(walk_to(scene,Vector2i(152,32)),"return to group")
	for id in [6,8,9]:
		group.contact = id
		check(group.command(KEY_5,actors,scene.get("_bases"),scene.get("_agriculture")),"dismiss one companion")
	scene._handle_save_action("save")
	var empty := store.load_latest()
	check(empty.get("generation") == 2 and empty["state"]["schema"] == 20 and empty["state"]["world"]["schema"] == 19 and empty["state"]["world"]["group"].is_empty(),"empty group cannot downgrade format")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)

func _run() -> void:
	await group_checks()
	await companion_boundary_checks()
	await companion_checks()
	centered_routine_checks()
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var body: CharacterBody2D = scene.get_node("Actors/Player")
	body.set_physics_process(false)
	check(scene._enable_shelter(),"isolated playable profile")
	var directory := ProjectSettings.globalize_path("user://oz-treatment-scene-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,AutoResidentCodec)
	scene.set("_outbreak_store",store)
	# Check an unmodified spawn and a community 8x4 claim, without injecting a worker.
	check(walk_to(scene,Vector2i(160,80)) and scene._shelter_command(KEY_F6,Vector3i.ZERO) and scene._base_command(KEY_B),"community claim")
	check(scene.get("_bases").base_view(1)["bounds"] == Rect2i(1,0,8,4),"community default stays compact")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_B
	event.shift_pressed = true
	event.pressed = true
	scene._unhandled_key_input(event)
	scene._physics_process(0.0)
	var expanded := Rect2i(-3,-6,16,16)
	check(scene.get("_bases").base_view(1)["bounds"] == expanded and scene.get("_territory") == expanded,"Shift+B expands existing territory")
	check(scene._community_text().contains("16×16") and scene._community_text().contains("X -3 a 12"),"show actual limits")
	check(not scene._shelter_command(scene.EXPAND_BASE,Vector3i.ZERO),"reject repeated expansion")
	check(scene.get("_agriculture")._worker_target(1,Vector3i(10,4,0)) and not scene.get("_agriculture")._worker_target(1,Vector3i(10,1,0)),"new soil available, street excluded")
	var plot := Vector3i(10,3,0)
	for key in [KEY_F7,KEY_F8,KEY_F10]:
		check(scene._shelter_command(key,plot),"default population command %d" % key)
	var result_label: Label = scene.get_node("HUD/CommunityResult")
	check(result_label.visible and result_label.text.contains("Ordem #1 criada"),"assignment receipt")
	check(scene.get_node("SelectedCivilian").visible,"selected worker highlighted")
	check(not scene._shelter_command(KEY_F10,plot) and result_label.text.contains("Ordem ativa"),"busy worker reason")
	check(not scene._shelter_command(KEY_8,plot) and result_label.text.contains("em falta na mochila"),"empty pack feedback")
	check(scene._shelter_command(KEY_7,plot) and result_label.text.contains("Pedra"),"selected item feedback")
	var first: int = scene.get("_worker")
	check(scene.simulation().registry.actor_view(first)["pixel"] == Vector2i(152,32),"nearest initial civilian")
	var fresh: RefCounted = scene.get("_agriculture").planting_orders()
	for i in range(480):
		if fresh.latest(first).get("state") == "materials":
			break
		scene._physics_process(0.0)
	check(fresh.busy(first) and fresh.latest(first).get("state") == "materials","default worker reaches plot")
	var held: Vector2i = scene.simulation().registry.actor_view(first)["pixel"]
	for i in range(24):
		scene._physics_process(0.0)
	check(scene.simulation().registry.actor_view(first)["pixel"] == held,"no routine drift during assignment")
	var expanded_state: Dictionary = scene.capture_play_state()
	check(not expanded_state.is_empty() and scene.restore_play_state(expanded_state) and scene.get("_bases").base_view(1)["bounds"] == expanded,"expanded base persists")
	check(scene.get("_agriculture").planting_orders().member_base(first) == 1 and scene.get("_agriculture").planting_orders().busy(first),"expanded base preserves member and task")
	check(not scene.get("_territory").has_area(),"restore hides overlay")
	body.set_physics_process(false)
	var historical: Dictionary = wet_state()
	check(not historical.is_empty() and scene.restore_play_state(historical),"restore paid wet fixture")
	if historical.is_empty():
		scene.queue_free()
		quit(1)
		return
	body.set_physics_process(false)
	var survival: RefCounted = scene.get("_survival")
	var farm: RefCounted = scene.get("_agriculture")
	check(farm.collector_view(1)["reserve"] == 4 and scene.get("_maintenance").stock_view(1)["counts"] == {"wood":2,"stone":1},"actual raw water and fuel after collector")
	check(not scene._shelter_command(KEY_0,scene._player_base_cell()),"cannot operate without station")
	check(queue_key(scene,KEY_Q) and scene.capture_play_state().is_empty(),"physical installation queued")
	scene._physics_process(0.0)
	check(farm.treatment_status(1) == "livre" and scene.get("_maintenance").stock_view(1)["counts"] == {"wood":1},"installed paid station")
	check(not scene._shelter_command(KEY_Q,scene._player_base_cell()),"duplicate station refused")
	check(queue_key(scene,KEY_0) and scene.capture_play_state().is_empty(),"physical batch start queued")
	scene._physics_process(0.0)
	check(farm.treatment_status(1) == "tratando" and farm.collector_view(1)["reserve"] == 2 and scene.get("_maintenance").stock_view(1)["counts"].is_empty(),"start reserves raw and fuel, no output")
	check(not scene._shelter_command(KEY_0,scene._player_base_cell()),"early pickup denied")
	var hud: Label = scene.get_node("HUD/OutbreakStatus")
	var footer: Label = scene.get_node("HUD/Location")
	var viewport_size: Vector2 = scene.get_viewport().get_visible_rect().size
	check(hud.text.contains("Q trat. 0 operar: tratando"),"HUD exact status")
	check(hud.position.x+hud.get_minimum_size().x <= viewport_size.x and hud.position.y+hud.get_minimum_size().y <= footer.position.y,"HUD fits")
	scene.set("_pending_save_action","save")
	scene._physics_process(0.0)
	var saved: Dictionary = scene.capture_play_state()
	check(saved.get("schema") == 20 and saved["world"].get("schema") == 16 and store.load_latest().get("state") == saved,"F5 exact in-flight batch")
	var before: Dictionary = saved.duplicate(true)
	var bad: Dictionary = saved.duplicate(true)
	bad["world"]["agriculture_state"]["agriculture"]["treatments"][0]["ready_tick"] = Farm.MAX_TICK+1
	check(not scene.restore_play_state(bad) and scene.capture_play_state() == before,"invalid deadline restore atomic")
	check(scene._shelter_command(KEY_N,scene._player_base_cell()) and not scene._shelter_command(KEY_0,scene._player_base_cell()),"abandoned operation denied")
	scene.set("_pending_save_action","load")
	scene._physics_process(0.0)
	body.set_physics_process(false)
	check(scene.capture_play_state() == saved and scene.get("_agriculture").treatment_status(1) == "tratando","F9 exact in-flight batch and claim")
	survival = scene.get("_survival")
	farm = scene.get("_agriculture")
	var sim: RefCounted = scene.simulation()
	var passed: bool = true
	# Drive the same authoritative runtime clock, without drawing 18k frames.
	for i in range(Farm.TREATMENT_TICKS):
		if farm.treatment_status(1) == "pronto":
			break
		if not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false):
			passed = false
			break
	check(passed and farm.treatment_status(1) == "pronto","actual runtime reaches ready")
	check(walk_to(scene,Vector2i(160,80)) and not scene._shelter_command(KEY_0,scene._player_base_cell()) and walk_to(scene,Vector2i(96,80)),"remote collection denied")
	check(queue_key(scene,KEY_0),"physical collection queued")
	scene._physics_process(0.0)
	check(farm.treatment_status(1) == "livre" and scene.get("_maintenance").stock_view(1)["counts"] == {"water":1},"collected potable water once")
	check(not scene._shelter_command(KEY_0,scene._player_base_cell()),"no repeated output without fuel")
	check(survival.transfer_base_stock(1,"water",1,false) and survival.consume("water"),"treated unit consumed through normal path")
	check(scene.simulation().registry.mark_dead(1),"death fixture")
	scene._physics_process(0.0)
	scene._handle_save_action("save")
	check(scene.player_dead() and store.load_latest().get("generation") == 1,"death cannot overwrite")
	scene._handle_save_action("load")
	body.set_physics_process(false)
	check(not scene.player_dead() and scene.capture_play_state() == saved,"reload pending from death")
	check(walk_to(scene,Vector2i(336,80)) and scene.get("_bases").create_base(Rect2i(10,2,3,2)) == 2,"community base")
	check(not scene.get("_bases").expand_community(2) and scene.get("_bases").base_view(2)["bounds"] == Rect2i(10,2,3,2),"overlap refused without changing either base")
	var worker: int = scene.simulation().registry.spawn_at(Vector2i(408,80))
	var target := Vector3i(10,3,0)
	check(not queue_key(scene,KEY_F10),"closed panel ignores assignment")
	for key in [KEY_F6,KEY_F7]:
		check(queue_key(scene,key),"queue community key")
		scene._physics_process(0.0)
	check(result_label.text.contains("selecionado"),"selection confirmed")
	check(scene.get("_worker") == worker and scene.capture_play_state()["world"]["schema"] == 16,"select without enrollment")
	check(not scene._shelter_command(KEY_F10,target) and scene._community_text().contains("Custo"),"cost before explicit enrollment")
	check(result_label.text.contains("Use F8"),"enrollment hint")
	check(queue_key(scene,KEY_F8),"bind key")
	scene._physics_process(0.0)
	var board: RefCounted = scene.get("_agriculture").planting_orders()
	check(result_label.text.contains("vinculado à base #2"),"enrollment confirmed")
	check(scene._shelter_command(KEY_F4,target),"pause autonomous tasks for explicit order regression")
	var idle: Vector2i = scene.simulation().registry.actor_view(worker)["pixel"]
	for i in range(18):
		scene._physics_process(0.0)
	check(scene.simulation().registry.actor_view(worker)["pixel"] != idle and scene.get("_bases").worker_inside(2,worker),"idle member walks inside own base")
	check(board.member_base(worker) == 2 and queue_key(scene,KEY_F10),"explicit bind and queue order")
	scene.get("_shelter_pending")["cell"] = target
	for i in range(12):
		scene._physics_process(0.0)
		if board.view(1).get("state") == "walking":
			break
	check(board.latest(worker).get("state") == "walking" and scene._community_text().contains("a caminho"),"runtime starts walking")
	scene._handle_save_action("save")
	var pending: Dictionary = scene.capture_play_state()
	check(pending.get("schema") == 26 and pending["world"].get("schema") == 20 and pending["world"]["world"].get("schema") == 17 and store.load_latest().get("state") == pending,"F5 community and treatment together")
	if pending.get("schema") == 26 and pending["world"].get("schema") == 20 and pending["world"]["world"].get("schema") == 17:
		var invalid := pending.duplicate(true)
		invalid["world"]["world"]["community"]["orders"][0]["worker"] = 1
		check(not scene.restore_play_state(invalid) and scene.capture_play_state() == pending,"invalid actor keeps live scene intact")
		check(scene._shelter_command(KEY_BACKSPACE,target) and board.view(1)["state"] == "cancelled","cancel via panel")
		check(result_label.text.contains("cancelada"),"cancel confirmed")
		scene._handle_save_action("load")
		check(not result_label.visible and not scene.get_node("SelectedCivilian").visible,"restore hides stale feedback")
		body.set_physics_process(false)
		check(scene.capture_play_state() == pending and scene.get("_agriculture").planting_orders().view(1).get("state") == "walking","F9 restores walking worker")
		check(scene.get("_agriculture").treatment_status(1) == "tratando","pending treatment preserved")
		check(not scene.get("_community_open") and scene.get("_worker") == 0,"load clears panel selection")
		board = scene.get("_agriculture").planting_orders()
		for i in range(120):
			scene._physics_process(0.0)
		check(board.view(1)["state"] == "materials","wait for local resources")
		survival = scene.get("_survival")
		check(walk_to(scene,Policy.SEED_SOURCE_PIXEL) and survival.take(4,"seed",2) and walk_to(scene,Vector2i(32,32)) and survival.take(1,"water",1),"collect resources")
		check(walk_to(scene,Vector2i(336,80)) and scene._shelter_command(KEY_F6,target),"return to community")
		for item in ["seed","seed","water"]:
			scene.set("_stock_index",scene.STOCK_ITEMS.find(item))
			check(scene._shelter_command(KEY_8,target) and result_label.text.contains("Depósito confirmado"),"deposit "+item)
		check(scene._community_text().contains("Mochila 0") and scene._community_text().contains("Estoque 2 / 1"),"stock counters before work")
		check(scene._shelter_command(KEY_F6,target),"close panel")
		for i in range(18):
			scene._physics_process(0.0)
		check(board.view(1)["state"] == "done" and not scene.get("_agriculture").plot_view(target).is_empty() and scene.get("_maintenance").stock_view(2)["counts"] == {"seed":1},"one debit and one plot")
		check(scene._shelter_command(KEY_F6,target) and scene._shelter_command(KEY_F7,target) and scene._shelter_command(KEY_DELETE,target) and not board.member_base(worker),"leave via panel")
		check(result_label.text.contains("desvinculado") and scene._community_text().contains("SEM VÍNCULO LOCAL"),"leave confirmed")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SHELTER_TREATMENT_SCENE_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_TREATMENT_SCENE_PASS")
	quit(0 if failures == 0 else 1)
