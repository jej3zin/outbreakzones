extends SceneTree
const Bases = preload("res://shelter/base_registry.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	var pixel: Vector2i = actors.actor_view(1)["pixel"]
	for i in range(64):
		if pixel == target:
			return true
		var delta := target-pixel
		pixel += Vector2i(clampi(delta.x,-8,8),clampi(delta.y,-8,8))
		if not actors.sync_player_position(pixel,0):
			return false
	return false

func _initialize() -> void:
	var actors = Registry.new()
	var bases = Bases.new()
	var a := Rect2i(1,0,2,3)
	var b := Rect2i(3,0,2,3)
	check(bases.create_base(a) == 0 and bases.snapshot().is_empty(),"unconfigured")
	check(actors.configure([120,120,120,120],10000,2701) and actors.spawn_at(Vector2i(64,32)) == 1 and actors.bind_player(1),"owner")
	check(bases.configure(actors) and not bases.configure(actors) and bases.owns_registry(actors),"bound once")
	check(bases.create_base(a) == 1 and bases.active_id() == 1,"first base")
	check(bases.create_base(a) == 0 and bases.create_base(Rect2i(2,1,2,2)) == 0,"no overlapping claims")
	check(bases.create_base(b) == 0,"remote claim rejected")
	check(bases.create_base(Rect2i(2,1,0,1)) == 0 and bases.create_base(Rect2i(2,1,17,1)) == 0,"bounded area")
	check(bases.create_base({"bounds":a}) == 0 and not Bases.valid_bounds(Rect2i(31,31,2,2)),"invalid geometry")
	check(bases.base_at(Vector3i(2,1,0)) == 1 and bases.base_at(Vector3i(3,1,0)) == 0 and bases.base_at(Vector3i(2,1,1)) == 0,"floor and half-open bounds")
	check(walk_to(actors,Vector2i(96,32)),"travel to second base")
	check(bases.create_base(b) == 2 and bases.active_id() == 2,"adjacent second base")
	check(bases.base_view(1)["claimed"] and bases.base_view(2)["claimed"],"multiple simultaneous claims")
	check(not bases.occupy(1) and not bases.abandon(1),"remote action refused")
	check(bases.abandon(2) and bases.active_id() == 0 and not bases.base_view(2)["claimed"],"abandon without deletion")
	check(bases.base_at(Vector3i(3,1,0)) == 2 and bases.create_base(b) == 0,"abandoned identity reserved")
	check(bases.occupy(2) and bases.active_id() == 2 and not bases.occupy(2),"reoccupy existing claim")
	check(walk_to(actors,Vector2i(64,32)) and bases.occupy(1),"transfer active base by travel")
	check(bases.base_view(2)["claimed"] and bases.active_id() == 1,"other base retained")
	var saved: Dictionary = bases.snapshot()
	var detached: Dictionary = bases.base_view(1)
	detached["claimed"] = false
	check(bases.snapshot() == saved,"detached projection")
	var restored = Bases.new()
	check(restored.configure(actors) and restored.restore(saved) and restored.snapshot() == saved,"exact independent restore")
	for mode in range(9):
		var bad: Dictionary = saved.duplicate(true)
		match mode:
			0: bad["schema"] = 2
			1: bad["next_id"] = 99
			2: bad["active_id"] = 99
			3: bad["bases"][0]["claimed"] = false
			4: bad["bases"][1]["bounds"] = a
			5: bad["bases"][1]["id"] = 1
			6: bad["bases"][1]["claimed"] = 1
			7: bad["bases"][1]["bounds"] = Rect2i(-33,0,1,1)
			8: bad["bases"][1]["unexpected"] = 1
		check(not restored.restore(bad) and restored.snapshot() == saved,"atomic rejection %d" % mode)
	check(restored.abandon(1) and bases.snapshot() == saved,"independent authority")
	var capped: Dictionary = {"schema":1,"next_id":Bases.MAX_BASES+1,"active_id":0,"bases":[]}
	for i in range(Bases.MAX_BASES):
		capped["bases"].append({"id":i+1,"bounds":Rect2i(i-32,-32,1,1),"claimed":false})
	check(restored.restore(capped),"capacity fixture")
	check(restored.create_base(a) == 0,"capacity enforced")
	check(actors.mark_dead(1) and not bases.abandon(1) and bases.create_base(Rect2i(2,3,1,1)) == 0,"dead owner blocked")
	print("OZ_SHELTER_BASES_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_BASES_PASS")
	quit(0 if failures == 0 else 1)
