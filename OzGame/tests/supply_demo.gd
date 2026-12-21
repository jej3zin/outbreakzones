extends "res://tests/test_auto_supply.gd"
## Separate visual fixture; normal Shelter never creates this test base.
var _demo: Node
var _readout: Label
var _source_label: Label
var _stock_label: Label
var _carrier_label: Label
var _last := ""
var _previous_clock: RefCounted

func marker(pixel: Vector2, color: Color) -> Label:
	var line:=Line2D.new()
	line.points=PackedVector2Array([pixel+Vector2(-12,-12),pixel+Vector2(12,-12),pixel+Vector2(12,12),pixel+Vector2(-12,12),pixel+Vector2(-12,-12)])
	line.width=2
	line.default_color=color
	line.z_index=9
	_demo.add_child(line)
	var label:=Label.new()
	label.position=pixel+Vector2(-22,14)
	label.z_index=9
	label.add_theme_font_size_override("font_size",12)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",4)
	_demo.add_child(label)
	return label

func _run() -> void:
	_demo=fixture()
	current_scene=_demo
	_demo.set("_stock_index",4) # Water selected in F6.
	check(source(_demo)==3 and stock(_demo)==0 and cargo(_demo,worker).is_empty() and not _demo.get("_maintenance").supply_enabled(1,"water"),"ready for F3")
	var initial: Dictionary=_demo.capture_play_state()
	var dir:=ProjectSettings.globalize_path("user://oz-supply-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store:=Store.new(dir,Codec)
	_demo.set("_outbreak_store",store)
	_demo._handle_save_action("save")
	check(store.load_latest().get("state")==initial,"initial demo checkpoint")
	if failures>0:
		quit(1)
		return
	_source_label=marker(Vector2(32,32),Color("64dfff"))
	_stock_label=marker(Vector2(_demo.get("_maintenance").ration_point(1)["pixel"]),Color("83ffad"))
	_carrier_label=Label.new()
	_carrier_label.z_index=9
	_carrier_label.add_theme_font_size_override("font_size",12)
	_carrier_label.add_theme_color_override("font_color",Color("ffdc74"))
	_carrier_label.add_theme_color_override("font_outline_color",Color.BLACK)
	_carrier_label.add_theme_constant_override("outline_size",4)
	_demo.add_child(_carrier_label)
	_readout=Label.new()
	_readout.position=Vector2(12,277)
	_readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_readout.add_theme_font_size_override("font_size",13)
	var backing:=StyleBoxFlat.new()
	backing.bg_color=Color("102331f2")
	backing.set_content_margin_all(3)
	_readout.add_theme_stylebox_override("normal",backing)
	_demo.get_node("HUD").add_child(_readout)
	_update_readout()
	_demo._refresh_preview()
	print("OZ_SUPPLY_DEMO_READY: F6 depois F3 (água selecionada); F9 carrega o cenário inicial.")
	if OS.get_cmdline_user_args().has("--probe"):
		ticks(_demo,30)
		check(source(_demo)==3 and stock(_demo)==0,"no transfer while disabled")
		check(_demo._shelter_command(KEY_F6,SITE) and _demo._shelter_command(KEY_F3,SITE),"F3 water permission")
		check(until_action(_demo,worker,"pickup"),"pickup")
		_update_readout()
		check(source(_demo)==2 and stock(_demo)==0 and not cargo(_demo,worker).is_empty(),"real cargo in transit")
		check(until_action(_demo,worker,"deposit"),"deposit")
		_update_readout()
		check(source(_demo)==2 and stock(_demo)==1 and cargo(_demo,worker).is_empty(),"real stock credit")
		ticks(_demo,360)
		_update_readout()
		check(source(_demo)==0 and stock(_demo)==3 and cargo(_demo,worker).is_empty(),"all three conserved")
		_demo._handle_save_action("load")
		_demo.get_node("Actors/Player").set_physics_process(false)
		_demo.set("_stock_index",4)
		_update_readout()
		check(_demo.capture_play_state()==initial,"F9 reset")
		print("SUPPLY DEMO PROBE: %d checks, %d failures" % [checks,failures])
		_demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	_demo.get_node("Actors/Player").set_physics_process(true)
	_demo.set_physics_process(true)

func _update_readout() -> void:
	if not is_instance_valid(_demo) or not is_instance_valid(_readout):
		return
	var current_clock: RefCounted=_demo.simulation().clock
	if _previous_clock!=current_clock:
		_previous_clock=current_clock
		_demo.set("_stock_index",4)
	var enabled: bool=_demo.get("_maintenance").supply_enabled(1,"water")
	var at_source:=source(_demo)
	var at_base:=stock(_demo)
	var carrying:=0 if cargo(_demo,worker).is_empty() else 1
	var status:="DEMO água: fonte %d | NPC %d | base %d | F3 %s | F6/F3 | F9" % [at_source,carrying,at_base,"ON" if enabled else "OFF"]
	if status!=_last:
		_readout.text=status
		_source_label.text="FONTE %d" % at_source
		_stock_label.text="BASE %d" % at_base
		_last=status
		print("OZ_SUPPLY_DEMO SOURCE=%d CARGO=%d STOCK=%d F3=%s" % [at_source,carrying,at_base,"ON" if enabled else "OFF"])
	var row: Dictionary=_demo.simulation().registry.actor_view(worker)
	if not row.is_empty():
		_carrier_label.position=Vector2(row["pixel"])+Vector2(-16,-30)
		_carrier_label.text="ÁGUA x1" if carrying else "NPC"

func _process(_delta: float) -> bool:
	_update_readout()
	return false
