extends "res://tests/test_scout_reports.gd"
## The eyewitness actually scouts and sees a source and a threat. Fixture
## positioning walks the eyewitness back legally. The live exchange is normal AI.
var demo: Node
var readout: Label
var witness_label: Label
var listener_label: Label
var demo_camera: Camera2D
var observed_exchange:=false
var last_source: Dictionary={}
var last_danger: Dictionary={}
var saved_start: Dictionary={}

func actor_label(color: Color) -> Label:
	var label:=Label.new()
	label.z_index=9
	label.add_theme_font_size_override("font_size",13)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",4)
	demo.add_child(label)
	return label

func _run() -> void:
	demo=setup_reports()
	current_scene=demo
	if failures>0:
		quit(1)
		return
	saved_start=demo.capture_play_state()
	_start_tick=demo.get("_maintenance")._scout_now()
	check(saved_start.get("schema") in [27,28] and demo.get("_maintenance").scout_report_checkpoint().is_empty(),"before communication")
	var directory:=ProjectSettings.globalize_path("user://oz-reports-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(directory,Reports)
	demo.set("_outbreak_store",store)
	demo._handle_save_action("save")
	check(store.load_latest().get("state")==saved_start,"F9 restores before contact")
	witness_label=actor_label(Color("ffdc74"))
	listener_label=actor_label(Color("84ffbb"))
	demo_camera=Camera2D.new()
	demo_camera.zoom=Vector2(1.2,1.2)
	demo.add_child(demo_camera)
	demo_camera.make_current()
	readout=Label.new()
	readout.position=Vector2(12,270)
	readout.add_theme_font_size_override("font_size",13)
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var backing:=StyleBoxFlat.new()
	backing.bg_color=Color("102331f2")
	backing.set_content_margin_all(4)
	readout.add_theme_stylebox_override("normal",backing)
	demo.get_node("HUD").add_child(readout)
	demo.set("_community_open",false)
	_update()
	demo._refresh_preview()
	print("OZ_REPORTS_DEMO_READY: testemunha e residente já vinculados; aguarde o contato e os relatos. F9 reinicia.")
	if OS.get_cmdline_user_args().has("--probe"):
		check(wait_report(demo),"normal AI shares during actual physical contact")
		_update()
		check(observed_exchange and last_source["sender"]==worker and last_danger["sender"]==worker,"HUD observes real reports with eyewitness")
		check(direct(demo,listener,Memory.SOURCE,3).is_empty(),"listener learned without directly seeing source")
		demo._handle_save_action("load")
		demo.get_node("Actors/Player").set_physics_process(false)
		_update()
		check(demo.get("_maintenance").scout_report_checkpoint().is_empty() and not observed_exchange,"F9 clears demo reports by restoring prior save")
		check(wait_report(demo),"repeat autonomous exchange")
		print("SCOUT REPORTS DEMO: %d checks, %d failures"%[checks,failures])
		demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	# Give the player a moment to see the two residents before any simulation
	# tick. No forced report or extra time in the simulation itself.
	await create_timer(2.0).timeout
	if not is_instance_valid(demo):
		return
	demo.get_node("Actors/Player").set_physics_process(true)
	demo.set_physics_process(true)

func _update() -> void:
	if not is_instance_valid(demo) or not is_instance_valid(readout):
		return
	var sim: RefCounted=demo.simulation()
	var a: Vector2i=sim.registry.actor_view(worker)["pixel"]
	var b: Vector2i=sim.registry.actor_view(listener)["pixel"]
	demo_camera.position=(Vector2(a)+Vector2(b))*0.5
	if not demo_camera.is_current():
		demo_camera.make_current()
	witness_label.position=Vector2(a)+Vector2(-62,-36)
	witness_label.text="TESTEMUNHA #%d"%worker
	listener_label.position=Vector2(b)+Vector2(-6,8)
	listener_label.text="RECEPTOR #%d"%listener
	var rs:=reported(demo,listener,Memory.SOURCE,3)
	var rd:=reported(demo,listener,Memory.DANGER)
	if not rs.is_empty():
		last_source=rs
	if not rd.is_empty():
		last_danger=rd
	# Detect loading the prepared snapshot even if later direct observation
	# supersedes the reports; do not falsely retain a success after F9.
	if demo.get("_maintenance")._scout_now()<=_start_tick and rs.is_empty() and rd.is_empty():
		last_source={}
		last_danger={}
	observed_exchange=not last_source.is_empty() and not last_danger.is_empty()
	var report_count: Dictionary=demo.get("_maintenance").scout_report_summary(listener)
	var text_lines: Array[String]=[]
	if observed_exchange:
		text_lines.append("RELATOS RECEBIDOS de #%d: fonte distante #3 + perigo"%worker)
	else:
		text_lines.append("Aguardando conversa dentro da base...")
	text_lines.append("Relatos ativos: fontes %d | riscos %d | distância %d px"%[report_count["sources"],report_count["danger"],roundi(a.distance_to(b))])
	text_lines.append("F9 reinicia | F6 abre comunidade | câmera de teste")
	readout.text="\n".join(text_lines)

var _start_tick: int=0

func _process(_delta: float) -> bool:
	_update()
	return false
