extends "res://tests/test_auto_repair_behavior.gd"
## Standalone homologation fixture. Never used by normal scene startup.
const Site = preload("res://shelter/placement.gd")
var _demo: Node
var _target_label: Label
var _readout: Label
var _last_readout := ""

func _run() -> void:
	_demo = fixture()
	current_scene = _demo
	var actors: RefCounted = _demo.simulation().registry
	var board: RefCounted = _demo.get("_agriculture").planting_orders()
	var worker: int = actors.spawn_at(Vector2i(464,80))
	check(worker>0 and board.enroll(1,worker),"demo resident enrolled")
	ticks(_demo,6)
	check(hp(_demo,A)==30 and stock(_demo)=={"wood":3} and not _demo.get("_maintenance").worker_repair_enabled(1),"initial demo HP, stock and F12 disabled")
	var initial: Dictionary = _demo.capture_play_state()
	check(not initial.is_empty(),"valid demo checkpoint")
	# Separate directory even if launched without the Linux isolation wrapper.
	var dir := ProjectSettings.globalize_path("user://oz-repair-demo-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var store := Store.new(dir,Codec)
	_demo.set("_outbreak_store",store)
	_demo._handle_save_action("save")
	check(store.load_latest().get("state")==initial,"initial demo saved for F9")
	if failures>0:
		quit(1)
		return

	var center := Vector2(Site.center(A))
	var outline := Line2D.new()
	outline.name = "RepairDemoTarget"
	outline.points = PackedVector2Array([center+Vector2(-16,-16),center+Vector2(16,-16),center+Vector2(16,16),center+Vector2(-16,16),center+Vector2(-16,-16)])
	outline.width = 2
	outline.default_color = Color("ffcb52")
	outline.z_index = 9
	_demo.add_child(outline)
	_target_label=Label.new()
	_target_label.position=center+Vector2(-31,16)
	_target_label.z_index=9
	_target_label.add_theme_font_size_override("font_size",12)
	_target_label.add_theme_color_override("font_color",Color("ffcb52"))
	_target_label.add_theme_color_override("font_outline_color",Color.BLACK)
	_target_label.add_theme_constant_override("outline_size",4)
	_demo.add_child(_target_label)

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
	print("OZ_REPAIR_DEMO_READY: F6 depois F12; F9 restaura o cenário inicial.")

	if OS.get_cmdline_user_args().has("--probe"):
		ticks(_demo,30)
		check(hp(_demo,A)==30 and stock(_demo)=={"wood":3},"no repairs before opt-in")
		check(_demo._shelter_command(KEY_F6,A) and _demo._shelter_command(KEY_F12,A),"opt-in by real commands")
		ticks(_demo,300)
		_update_readout()
		check(hp(_demo,A)==80 and stock(_demo)=={"wood":1},"demo repair consumes two wood")
		_demo._handle_save_action("load")
		_demo.get_node("Actors/Player").set_physics_process(false)
		_update_readout()
		check(_demo.capture_play_state()==initial,"F9 returns demo to initial HP and inventory")
		print("REPAIR DEMO PROBE: %d checks, %d failures" % [checks,failures])
		_demo.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return

	_demo.get_node("Actors/Player").set_physics_process(true)
	_demo.set_physics_process(true)

func _update_readout() -> void:
	if not is_instance_valid(_demo) or not is_instance_valid(_readout):
		return
	var health := hp(_demo,A)
	var wood: int = stock(_demo).get("wood",0)
	var policy: bool = _demo.get("_maintenance").worker_repair_enabled(1)
	var mode := "ON" if policy else "OFF"
	var status := "DEMO | Alvo %d/100 HP | Madeira %d | F12 %s | F6/F12 | F9 reiniciar" % [health,wood,mode]
	if status!=_last_readout:
		_readout.text=status
		_target_label.text="ALVO %d HP" % health
		_last_readout=status
		print("OZ_REPAIR_DEMO HP=%d WOOD=%d F12=%s" % [health,wood,mode])

func _process(_delta: float) -> bool:
	_update_readout()
	return false
