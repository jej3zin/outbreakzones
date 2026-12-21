extends "res://tests/test_auto_resident.gd"
## Two isolated scenarios using the normal enrollment and autonomy controls.
const Site = preload("res://shelter/placement.gd")
var demo: Node
var readout: Label
var target_label: Label
var worker_label: Label
var base_label: Label
var repair_mode := false
var last := ""

func label_at(pixel: Vector2,color: Color) -> Label:
	var label := Label.new()
	label.position=pixel
	label.z_index=9
	label.add_theme_font_size_override("font_size",12)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",4)
	demo.add_child(label)
	return label

func mark(pixel: Vector2,color: Color) -> Label:
	var line := Line2D.new()
	line.points=PackedVector2Array([pixel+Vector2(-12,-12),pixel+Vector2(12,-12),pixel+Vector2(12,12),pixel+Vector2(-12,12),pixel+Vector2(-12,-12)])
	line.width=2
	line.default_color=color
	line.z_index=9
	demo.add_child(line)
	return label_at(pixel+Vector2(-24,14),color)

func _run() -> void:
	repair_mode=OS.get_cmdline_user_args().has("--repair")
	demo=repair_fixture() if repair_mode else supply_fixture()
	current_scene=demo
	var initial: Dictionary=demo.capture_play_state()
	var dir:=ProjectSettings.globalize_path("user://oz-resident-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,AutoCodec)
	demo.set("_outbreak_store",store)
	demo._handle_save_action("save")
	check(not initial.is_empty() and store.load_latest().get("state")==initial,"initial save")
	check(demo.get("_maintenance").autonomy_status(1)=="OFF","start unlinked")
	if failures>0:
		quit(1)
		return
	target_label=mark(Vector2(Site.center(BARRIER)) if repair_mode else Vector2(32,32),Color("ffcb52") if repair_mode else Color("64dfff"))
	base_label=mark(Vector2(demo.get("_maintenance").ration_point(1)["pixel"]),Color("83ffad"))
	worker_label=label_at(Vector2.ZERO,Color("ffdc74"))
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
	print("OZ_RESIDENT_DEMO_READY: F6, F7, F8. Depois observe. F4 pausa/retoma. F9 reinicia.")
	if OS.get_cmdline_user_args().has("--probe"):
		check(enroll(demo,BARRIER if repair_mode else SITE),"F8 enables autonomy")
		check(demo.get("_maintenance").autonomy_status(1)=="AUTO","auto enabled")
		if repair_mode:
			var explored:=false
			var returned:=false
			for i in range(440):
				ticks(demo,6)
				_update()
				var mode: String=demo.simulation().npc_scouting(worker)
				if mode in ["scout","observe"] and not demo.get("_bases").worker_inside(1,worker):
					explored=true
				if explored and demo.get("_bases").worker_inside(1,worker):
					returned=true
					break
			check(hp(demo)==80 and stock(demo,"wood")==1,"automatic repairs")
			check(explored and returned,"automatic scout and return")
		else:
			check(until_action(demo,worker,"pickup"),"automatic pickup")
			_update()
			check(until_action(demo,worker,"deposit"),"automatic deposit")
			ticks(demo,1000)
			_update()
			check(source(demo)==0 and stock(demo)==3,"water delivered")
		check(demo._shelter_command(KEY_F4,SITE) and demo.get("_maintenance").autonomy_status(1)=="OFF","pause")
		demo._handle_save_action("load")
		demo.get_node("Actors/Player").set_physics_process(false)
		_update()
		check(demo.capture_play_state()==initial,"reset")
		print("RESIDENT DEMO PROBE: %d checks, %d failures"%[checks,failures])
		demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	demo.get_node("Actors/Player").set_physics_process(true)
	demo.set_physics_process(true)

func _update() -> void:
	if not is_instance_valid(demo) or not is_instance_valid(readout):
		return
	var mode: String=demo.get("_maintenance").autonomy_status(1)
	var scout: String=demo.simulation().npc_scouting(worker)
	var item: String=str(cargo(demo,worker).get("item",""))
	var role: String={"scout":"Explorando","observe":"Observando","return":"Retornando"}.get(scout,"NPC" if item.is_empty() else "Carga: "+item)
	var info := "Alvo %d HP | Madeira %d"%[hp(demo),stock(demo,"wood")] if repair_mode else "Fonte água %d | Base água %d"%[source(demo),stock(demo)]
	var status := "%s | %s | %s\nF6/F7/F8 vincular | F4 autonomia | F9 reiniciar"%[mode,info,role]
	if status!=last:
		readout.text=status
		target_label.text="ALVO %d HP"%hp(demo) if repair_mode else "FONTE %d"%source(demo)
		base_label.text="BASE %d"%stock(demo,"wood" if repair_mode else "water")
		last=status
	var row: Dictionary=demo.simulation().registry.actor_view(worker)
	if not row.is_empty():
		worker_label.position=Vector2(row["pixel"])+Vector2(-18,-30)
		worker_label.text=role

func _process(_delta: float) -> bool:
	_update()
	return false
