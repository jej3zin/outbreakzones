extends "res://tests/test_scout_memory.gd"
## Real game simulation in an isolated two-phase demonstration: a previously
## unseen resource followed by an optional controlled threat fixture.
var demo: Node
var readout: Label
var worker_label: Label
var markers: Dictionary={}
var with_danger:=false
var enemy_spawned:=false
var discovered_at: int=-1
var previous_clock: RefCounted

func _mark(key: String,pixel: Vector2i,caption: String,color: Color) -> void:
	if not markers.has(key):
		var line:=Line2D.new()
		line.width=2
		line.default_color=color
		line.z_index=9
		line.points=PackedVector2Array([Vector2(-10,-10),Vector2(10,-10),Vector2(10,10),Vector2(-10,10),Vector2(-10,-10)])
		var label:=Label.new()
		label.position=Vector2(-18,12)
		label.add_theme_font_size_override("font_size",12)
		label.add_theme_color_override("font_color",color)
		label.add_theme_color_override("font_outline_color",Color.BLACK)
		label.add_theme_constant_override("outline_size",4)
		label.text=caption
		line.add_child(label)
		demo.add_child(line)
		markers[key]=line
	markers[key].position=Vector2(pixel)

func _run() -> void:
	with_danger=OS.get_cmdline_user_args().has("--danger")
	demo=discovery_fixture()
	current_scene=demo
	check(walk_player(demo,Vector2i(288,32)),"player within claim")
	var initial: Dictionary=demo.capture_play_state()
	var dir:=ProjectSettings.globalize_path("user://oz-scout-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,ScoutCodec)
	demo.set("_outbreak_store",store)
	demo._handle_save_action("save")
	check(not initial.is_empty() and store.load_latest().get("state")==initial,"initial checkpoint")
	if failures>0:
		quit(1)
		return
	readout=Label.new()
	readout.position=Vector2(12,277)
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	readout.add_theme_font_size_override("font_size",13)
	var backing:=StyleBoxFlat.new()
	backing.bg_color=Color("102331f2")
	backing.set_content_margin_all(3)
	readout.add_theme_stylebox_override("normal",backing)
	demo.get_node("HUD").add_child(readout)
	worker_label=Label.new()
	worker_label.z_index=9
	worker_label.add_theme_font_size_override("font_size",12)
	worker_label.add_theme_color_override("font_color",Color("ffdc74"))
	worker_label.add_theme_color_override("font_outline_color",Color.BLACK)
	worker_label.add_theme_constant_override("outline_size",4)
	demo.add_child(worker_label)
	_update()
	demo._refresh_preview()
	print("OZ_SCOUT_DEMO_READY: F6/F7/F8. Fonte #3 inicialmente desconhecida. F9 restaura. Modo ameaça de teste: "+str(with_danger))
	if OS.get_cmdline_user_args().has("--probe"):
		check(enroll(demo,C),"activate through F8")
		for i in range(1000):
			ticks(demo,6)
			_update()
			if known(demo,3) and (not with_danger or demo.get("_maintenance").scout_memory_summary(worker)["danger"]>0):
				break
		check(known(demo,3),"unknown source discovered")
		check(markers.has("source3"),"observed resource marker")
		if with_danger:
			check(enemy_spawned and demo.get("_maintenance").scout_memory_summary(worker)["danger"]>0,"sensed danger")
		demo._handle_save_action("load")
		demo.get_node("Actors/Player").set_physics_process(false)
		_update()
		check(demo.capture_play_state()==initial and markers.is_empty(),"F9 removes learned marks")
		print("SCOUT DEMO PROBE: %d checks, %d failures"%[checks,failures])
		demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	demo.get_node("Actors/Player").set_physics_process(true)
	demo.set_physics_process(true)

func _update() -> void:
	if not is_instance_valid(demo) or not is_instance_valid(readout):
		return
	var sim: RefCounted=demo.simulation()
	var clock: RefCounted=sim.clock
	if previous_clock!=clock:
		previous_clock=clock
		for marker in markers.values():
			marker.queue_free()
		markers.clear()
		discovered_at=-1
		enemy_spawned=false
	var now: int=clock.day_index()*108000+clock.tick_of_day()
	var maintenance: RefCounted=demo.get("_maintenance")
	var stats: Dictionary=maintenance.scout_memory_summary(worker)
	var seen:=false
	for row in maintenance.scout_memory_checkpoint():
		if row["worker"]!=worker:
			continue
		if row["kind"]==Memory.SOURCE:
			_mark("source%d"%row["value"],row["pixel"],"Fonte %d"%row["value"],Color("64dfff"))
			seen=seen or row["value"]==3
		elif row["kind"]==Memory.DANGER:
			var cell:=Vector2i(floori(float(row["pixel"].x)/32),floori(float(row["pixel"].y)/32))
			_mark("danger%s"%str(cell),row["pixel"],"RISCO",Color("ff796f"))
	if seen and discovered_at<0:
		discovered_at=now
		print("OZ_SCOUT_DEMO: fonte 3 descoberta.")
	if with_danger and not enemy_spawned and discovered_at>=0 and now-discovered_at>=120:
		# Demonstration-only controlled antagonist introduced after discovery.
		var pos: Vector2i=sim.registry.actor_view(worker)["pixel"]
		var id: int=sim.registry.spawn_at(pos+Vector2i(8,0))
		if id==0: id=sim.registry.spawn_at(pos+Vector2i(0,8))
		if id>0 and sim.registry.expose(id) and sim.registry.advance_ticks(480):
			enemy_spawned=true
			print("OZ_SCOUT_DEMO: ameaça introduzida no cenário isolado.")
	var mode: String=sim.npc_scouting(worker)
	var status: String={"scout":"Explorando","observe":"Observando","return":"Retornando"}.get(mode,"NPC")
	if sim.registry.actor_view(worker).get("state")==Registry.State.FLEE:
		status="Em fuga"
	readout.text="Memória: %d células | %d fontes | %d riscos | Fonte 3: %s\nF6/F7/F8 vincular | F4 pausar | F9 reiniciar"%[stats["visited"],stats["sources"],stats["danger"],"descoberta" if seen else "desconhecida"]
	var actor: Dictionary=sim.registry.actor_view(worker)
	if not actor.is_empty():
		worker_label.position=Vector2(actor["pixel"])+Vector2(-16,-30)
		worker_label.text=status

func _process(_delta: float) -> bool:
	_update()
	return false
