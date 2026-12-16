extends SceneTree
const Visual = preload("res://outbreak/npc_visual.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Brain = preload("res://outbreak/infected_brain.gd")
const Preview = preload("res://outbreak/outbreak.tscn")
var checks: int = 0
var failures: int = 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var r = Registry.new()
	r.configure([1,1,1,1],10000,7)
	r.configure_combat(8,20,10,6)
	var id: int = r.spawn_at(Vector2i(32,32))
	var other: int = r.spawn_at(Vector2i(36,32))
	r.sync_active(Vector2i.ZERO)
	var v := Visual.new()
	root.add_child(v)
	var sprite := v.get_node("Visual") as Sprite2D
	check(sprite.texture.get_size() == Vector2(256,256) and sprite.hframes == 4 and sprite.vframes == 4, "64x64 atlas frames")
	check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and sprite.position == Vector2(0,-24), "pixel filter and foot anchor")
	var before: Dictionary = r.snapshot()
	check(v.apply_view(r.entity(id),{},0) and v.visual_state()["appearance"] == Visual.Appearance.CIVILIAN and sprite.frame_coords == Vector2i(0,0), "civilian idle")
	check(r.snapshot() == before and v.position == Vector2(32,32), "presentation no mutation")
	check(not v.apply_view(r.entity(other),{},0), "stable identity")
	r.move_step(id,Vector2i.LEFT)
	check(v.apply_view(r.entity(id),{},6) and sprite.flip_h and v.visual_state()["pose"] == Visual.Pose.STEP_B, "walk left")
	r.move_step(id,Vector2i.RIGHT)
	check(v.apply_view(r.entity(id),{},12) and not sprite.flip_h and v.visual_state()["pose"] == Visual.Pose.STEP_A, "walk right")
	check(v.apply_view(r.entity(id),{},18) and v.visual_state()["pose"] == Visual.Pose.IDLE, "stop idle")
	r.expose(id)
	check(v.apply_view(r.entity(id),{},24) and v.visual_state()["appearance"] == Visual.Appearance.AFFECTED, "affected appearance")
	r.set_threat(id,true)
	check(v.apply_view(r.entity(id),{},30) and v.visual_state()["appearance"] == Visual.Appearance.FLEEING, "flee appearance")
	r.advance_ticks(4)
	check(v.apply_view(r.entity(id),{"intent":{"state":Brain.State.ATTACK}},36) and sprite.frame_coords == Vector2i(3,3), "infected attack intent pose")
	r.attack(other,id)
	check(v.apply_view(r.entity(id),{},42) and v.visual_state()["health"] == 80, "damage derived from registry")
	v.reset_motion()
	check(v.visual_state()["pose"] == Visual.Pose.IDLE and not sprite.flip_h, "restore motion reset")
	r.mark_dead(id)
	check(not v.apply_view(r.entity(id),{},48), "dead view rejected")
	v.queue_free()
	await process_frame

	var preview = Preview.instantiate()
	root.add_child(preview)
	await process_frame
	preview.set_physics_process(false)
	preview.get_node("Actors/Player").set_physics_process(false)
	var rr = preview.simulation().registry
	var npc := preview.get_node_or_null("Actors/NPC_2")
	check(npc is Visual and preview.marker_count() == 8, "actual scene uses atlas views")
	check(npc != null and npc.visual_state()["appearance"] == Visual.Appearance.AFFECTED, "actual exposed NPC")
	var saved: Dictionary = preview.capture_play_state()
	rr.mark_dead(2)
	preview._refresh_preview()
	check(preview.marker_count() == 7 and not preview.has_node("Actors/NPC_2"), "dead view removed")
	check(preview.restore_play_state(saved) and preview.marker_count() == 8 and preview.capture_play_state() == saved, "restore rebuilds presentation only")
	preview.get_node("Actors/Player").set_physics_process(false)
	preview.queue_free()
	await process_frame
	print("OZ_NPC_VISUAL_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_NPC_VISUAL_PASS")
	quit(0 if failures == 0 else 1)
