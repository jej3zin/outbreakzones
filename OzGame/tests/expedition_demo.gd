extends "res://tests/test_expedition.gd"
## Isolated demonstration. The setup really advances the normal AI through
## local scouting before the expedition; no mission, memory or cargo injected.
var demo: Node
var readout: Label
var worker_label: Label
var home_label: Label
var target_label: Label
var demo_camera: Camera2D
var cargo_mode:=false
var item: String=""
var picked_source: int=0
var initial_stock:=0
var initial_source:=0

func marked(pixel: Vector2i,color: Color,caption: String) -> Label:
	var line:=Line2D.new()
	line.points=PackedVector2Array([Vector2(-10,-10),Vector2(10,-10),Vector2(10,10),Vector2(-10,10),Vector2(-10,-10)])
	line.position=Vector2(pixel)
	line.width=2
	line.default_color=color
	line.z_index=9
	demo.add_child(line)
	var label:=Label.new()
	label.position=Vector2(-22,12)
	label.add_theme_font_size_override("font_size",12)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",4)
	label.text=caption
	line.add_child(label)
	return label

func _run() -> void:
	cargo_mode=OS.get_cmdline_user_args().has("--cargo")
	demo=prepare()
	current_scene=demo
	if cargo_mode:
		for i in range(3800):
			ticks(demo,6)
			var event: Dictionary=demo.simulation().npc_supply_actions().get(worker,{})
			if event.get("action")=="pickup" and outside_local(demo):
				item=event["item"]
				picked_source=event["source"]
				break
		check(not item.is_empty(),"real remote cargo prepared")
		initial_stock=stock(demo,item)
		initial_source=source(demo,picked_source,item)
	else:
		check(await_departure(demo),"normal autonomous expedition prepared")
	var initial: Dictionary=demo.capture_play_state()
	check(initial.get("schema")==28 and mission(demo).get("worker")==worker,"active mission")
	var dir:=ProjectSettings.globalize_path("user://oz-expedition-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,ExpCodec)
	demo.set("_outbreak_store",store)
	demo._handle_save_action("save")
	check(store.load_latest().get("state")==initial,"initial checkpoint")
	if failures>0:
		quit(1)
		return
	var home: Vector2i=demo.get("_maintenance").ration_point(1)["pixel"]
	home_label=marked(home,Color("83ffad"),"BASE")
	target_label=marked(mission(demo)["target"],Color("64dfff"),"DESTINO")
	worker_label=Label.new()
	worker_label.z_index=9
	worker_label.add_theme_font_size_override("font_size",13)
	worker_label.add_theme_color_override("font_color",Color("ffdc74"))
	worker_label.add_theme_color_override("font_outline_color",Color.BLACK)
	worker_label.add_theme_constant_override("outline_size",4)
	demo.add_child(worker_label)
	# Presentation only: show the base and working NPC without moving the
	# authoritative player, changing the active region, or altering saves.
	demo_camera=Camera2D.new()
	demo_camera.zoom=Vector2(0.8,0.8)
	demo.add_child(demo_camera)
	demo_camera.make_current()
	readout=Label.new()
	readout.position=Vector2(12,277)
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	readout.add_theme_font_size_override("font_size",13)
	var backing:=StyleBoxFlat.new()
	backing.bg_color=Color("102331f2")
	backing.set_content_margin_all(3)
	readout.add_theme_stylebox_override("normal",backing)
	demo.get_node("HUD").add_child(readout)
	_update()
	demo._refresh_preview()
	print("OZ_EXPEDITION_DEMO_READY: NPC já vinculado; observe viagem/retorno. F4 recolhe à base (F6 abre painel). F9 reinicia.")
	if OS.get_cmdline_user_args().has("--probe"):
		if cargo_mode:
			check(outside_local(demo) and mission(demo).get("phase")==Maintenance.EXP_RETURN,"remote cargo en route")
			check(until_action(demo,worker,"deposit",600),"physical remote deposit")
			_update()
			check(stock(demo,item)==initial_stock+1 and source(demo,picked_source,item)==initial_source and cargo(demo,worker).is_empty(),"exact conservation")
		else:
			check(await_remote(demo),"beyond old local radius")
			_update()
			check(await_home(demo),"physical return")
			_update()
			check(mission(demo).get("phase")==Maintenance.EXP_IDLE,"cooldown")
		demo._handle_save_action("load")
		demo.get_node("Actors/Player").set_physics_process(false)
		_update()
		check(demo.capture_play_state()==initial,"F9 resets active expedition")
		print("EXPEDITION DEMO PROBE: %d checks, %d failures"%[checks,failures])
		demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	demo.get_node("Actors/Player").set_physics_process(true)
	demo.set_physics_process(true)

func _update() -> void:
	if not is_instance_valid(demo) or not is_instance_valid(readout):
		return
	var row:=mission(demo)
	var pos: Vector2i=demo.simulation().registry.actor_view(worker)["pixel"]
	var home: Vector2i=demo.get("_maintenance").ration_point(1).get("pixel",Vector2i.ZERO)
	demo_camera.position=(Vector2(pos)+Vector2(home))*0.5
	if not demo_camera.is_current():
		demo_camera.make_current()
	var phase: String={Maintenance.EXP_OUT:"EM EXPEDIÇÃO",Maintenance.EXP_RETURN:"RETORNANDO",Maintenance.EXP_IDLE:"MISSÃO ENCERRADA"}.get(row.get("phase"),"SEM MISSÃO")
	var carrying: Dictionary=cargo(demo,worker)
	worker_label.position=Vector2(pos)+Vector2(-24,-28)
	worker_label.text=phase if carrying.is_empty() else "CARGA: "+str(carrying["item"])
	target_label.get_parent().visible=row.get("phase",Maintenance.EXP_IDLE)!=Maintenance.EXP_IDLE
	if target_label.get_parent().visible:
		target_label.get_parent().position=Vector2(row["target"])
	var info: String="Fora do alcance local: "+("SIM" if outside_local(demo) else "NÃO")
	if cargo_mode:
		info+=" | "+item+": estoque %d | fonte %d"%[stock(demo,item),source(demo,picked_source,item)]
	readout.text="%s | %s\nF6/F4 chamar de volta | F9 reiniciar | câmera de teste"%[phase,info]

func _process(_delta: float) -> bool:
	_update()
	return false
