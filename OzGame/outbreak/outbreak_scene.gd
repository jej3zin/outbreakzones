extends "res://world/world_scene.gd"
## Explicit opt-in preview. World geometry/player reused; World save actions disabled.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
var _simulation = Simulation.new()
var _markers: Dictionary = {}
var _outbreak_label: Label
var _display_counter: int = 0

func _ready() -> void:
	super._ready()
	if Engine.physics_ticks_per_second != WorldClock.TICKS_PER_SECOND:
		return
	var registry = Registry.new()
	var regions = Regions.new()
	var ai = Controller.new()
	# Synthetic DEV policy, not approved balance.
	if not registry.configure([120, 120, 120, 120], 10000, 2701) or not registry.configure_combat(12, 20, 10, 60) or not regions.configure(registry, 50, 40, 30, 80) or not ai.configure(registry, 120, 120, 12, 120):
		_fail_preview()
		return
	for i in range(8):
		var id: int = registry.spawn_at(Vector2i(64 + i * 22, 32))
		if id == 0 or (i < 2 and not registry.expose(id)):
			_fail_preview()
			return
	registry.sync_active(Vector2i.ZERO)
	regions.refresh()
	if not _simulation.configure(_clock, registry, regions, ai):
		_fail_preview()
		return
	_outbreak_label = Label.new()
	_outbreak_label.name = "OutbreakStatus"
	_outbreak_label.position = Vector2(12, 85)
	get_node("HUD").add_child(_outbreak_label)
	_save_notice.text = "Outbreak DEV | E escada | Save indisponível"
	_refresh_preview()
	print("OZ_OUTBREAK_READY")

func _fail_preview() -> void:
	push_error("Outbreak preview initialization failed")
	set_physics_process(false)
	get_tree().quit(1)

func _physics_process(_delta: float) -> void:
	if _simulation.clock == null:
		return
	if not _pending_save_action.is_empty():
		var action := _pending_save_action
		_pending_save_action = ""
		if action == "stairs":
			change_floor()
		else:
			_handle_save_action(action)
	_stream.sync_to(_player.global_position)
	_structures.sync_to(_player.global_position)
	if not _simulation.tick(Terrain.chunk_at(_player.global_position)):
		_fail_preview()
		return
	_refresh()
	# Presentation at 10 Hz; no second registry of actor state.
	_display_counter += 1
	if _display_counter % Simulation.AI_INTERVAL == 0:
		_refresh_preview()

func _refresh() -> void:
	super._refresh()
	_status.text = _status.text.replace("World DEV", "Outbreak DEV")

func _handle_save_action(_action: String) -> void:
	_save_notice.text = "Save de partida Outbreak ainda indisponível"

func _refresh_preview() -> void:
	var registry = _simulation.registry
	var visible_ids: Array[int] = []
	var center := Terrain.chunk_at(_player.global_position)
	for id in registry.active_ids():
		var actor: Dictionary = registry.entity(id)
		if actor["floor"] != _floor or (_floor == 1 and actor["chunk"] != center):
			continue
		visible_ids.append(int(id))
		if not _markers.has(id):
			var marker := Polygon2D.new()
			marker.name = "NPC_%d" % id
			marker.polygon = PackedVector2Array([Vector2(-5,-10), Vector2(5,-10), Vector2(5,0), Vector2(-5,0)])
			get_node("Actors").add_child(marker)
			_markers[id] = marker
		var node: Polygon2D = _markers[id]
		node.position = Vector2(actor["pixel"])
		node.color = Color("#b64b45") if actor["state"] == Registry.State.TRANSFORMED else (Color("#e6bf55") if actor["state"] == Registry.State.FLEE else Color("#75bbdb"))
	for id in _markers.keys():
		if not visible_ids.has(id):
			var node: Node2D = _markers[id]
			node.get_parent().remove_child(node)
			node.queue_free()
			_markers.erase(id)
	var regional: Dictionary = _simulation.regions.region(center)
	_outbreak_label.text = "NPCs: %d | Ativos: %d | Grupos: %d\nRegião: %s | Afetados: %d | Infectados: %d | Mortos: %d" % [
		registry.count(), registry.active_ids().size(), _simulation.groups().size(),
		["Civilização", "Infecção", "Colapso", "Sobrevivência", "Reconstrução"][regional["era"]],
		regional["affected"], regional["transformed"], regional["dead"]]

func simulation() -> RefCounted:
	return _simulation

func marker_count() -> int:
	return _markers.size()

func _ready_marker() -> String:
	return "OZ_OUTBREAK_WORLD_BASE_READY"
