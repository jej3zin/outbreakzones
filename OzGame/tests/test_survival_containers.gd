extends SceneTree
const Containers = preload("res://survival/container_registry.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
var _checks: int = 0
var _failures: int = 0

func check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FAIL: " + description)

func actors_at(pixel: Vector2i, floor: int = 0):
	var actors = Registry.new()
	check(actors.configure([2,3,4,5],10000,7), "configure actors")
	check(actors.spawn_at(pixel,floor) == 1 and actors.bind_player(1), "bind authoritative player")
	return actors

func total(state: Dictionary, item: String) -> int:
	var result: int = int(state["pack"]["counts"].get(item,0))
	for row in state["containers"]:
		result += int(row["inventory"]["counts"].get(item,0))
	return result

func _initialize() -> void:
	var actors = actors_at(Vector2i(32,32))
	var other: int = actors.spawn_at(Vector2i(40,32))
	var containers = Containers.new()
	check(not containers.seal() and containers.seed_container(Vector2i(32,32),0,1000,1000,{}) == 0, "unconfigured rejected")
	check(not containers.configure(actors,0,2500) and containers.configure(actors,1000,1100), "configure pack")
	check(not containers.configure(actors,1000,1100), "immutable owner and capacity")
	check(containers.seed_container(Vector2i(32,32),0,1000,1000,{"water":-1}) == 0, "negative stock rejected")
	check(containers.seed_container(Vector2i(32,32),0,1000,1000,{"water":2}) == 0, "source volume rejected")
	check(containers.seed_container(Vector2i(32,32),2,1000,1000,{}) == 0, "invalid floor")
	var near: int = containers.seed_container(Vector2i(48,32),0,5000,5000,{"water":3,"food":2})
	var far: int = containers.seed_container(Vector2i(80,32),0,5000,5000,{"water":1})
	var small: int = containers.seed_container(Vector2i(32,40),0,400,400,{})
	check(near == 1 and far == 2 and small == 3, "stable IDs, failed setup does not allocate")
	check(not containers.take(1,near,"water",1) and containers.snapshot().is_empty(), "commands require sealed setup")
	check(containers.seal() and not containers.seal(), "seal once")
	var before: Dictionary = containers.snapshot()
	check(containers.seed_container(Vector2i(32,32),0,5000,5000,{"water":1}) == 0 and containers.snapshot() == before, "no post-seal creation")
	check(containers.can_access(1,near) and not containers.can_access(1,far), "distance gate")
	check(not containers.can_access(other,near) and containers.pack_view(other).is_empty(), "owner gate")
	check(containers.container_view(1,far).is_empty(), "remote contents hidden")
	for bad in [0,-1,1.0,true,1001]:
		check(not containers.take(1,near,"water",bad) and containers.snapshot() == before, "invalid amount atomic")
	check(not containers.take(1,near,"unknown",1) and not containers.take(other,near,"water",1) and not containers.take(1,far,"water",1) and containers.snapshot() == before, "invalid source and owner atomic")
	check(containers.take(1,near,"water",2), "take to exact pack capacity")
	check(total(containers.snapshot(),"water") == total(before,"water"), "conservation after take")
	var filled: Dictionary = containers.snapshot()
	check(not containers.take(1,near,"water",1) and containers.snapshot() == filled, "pack overflow atomic")
	check(not containers.deposit(1,small,"water",1) and containers.snapshot() == filled, "container overflow atomic")
	check(containers.deposit(1,near,"water",2) and containers.snapshot() == before, "return stock exactly")
	check(not containers.deposit(1,near,"water",1) and containers.snapshot() == before, "no duplicate deposit")
	check(containers.take(1,near,"food",2), "take entire stack")
	var after: Dictionary = containers.snapshot()
	check(not containers.take(1,near,"food",1) and containers.snapshot() == after, "depleted source cannot mint")
	var leaked: Dictionary = containers.pack_view(1)
	leaked["counts"].clear()
	var leaked_source: Dictionary = containers.container_view(1,near)
	leaked_source["counts"]["water"] = 99
	check(containers.snapshot() == after, "views independent")
	check(containers.deposit(1,near,"food",2), "restore food stock")
	# Position is live, not captured at setup. Move authoritative sample in valid steps.
	for x in range(40,81,8):
		check(actors.sync_player_position(Vector2i(x,32),0), "move player sample")
	check(containers.can_access(1,far) and containers.take(1,far,"water",1), "approach unlocks source")
	check(actors.mark_dead(1), "player dies")
	var dead: Dictionary = containers.snapshot()
	check(not containers.can_access(1,far) and not containers.take(1,far,"water",1) and not containers.deposit(1,far,"water",1) and containers.snapshot() == dead, "dead player cannot transfer")
	# Both endpoints walkable, but a building wall blocks access.
	var wall_actors = actors_at(Vector2i(105,145))
	var wall = Containers.new()
	wall.configure(wall_actors,2000,2000)
	var blocked: int = wall.seed_container(Vector2i(130,145),0,2000,2000,{"water":1})
	check(blocked > 0 and wall.seal(), "wall fixture")
	check(not wall.can_access(1,blocked) and not wall.take(1,blocked,"water",1), "no through-wall loot")
	# Same pixel on another floor is not accessible.
	var stair_actors = actors_at(Vector2i(260,228))
	var stairs = Containers.new()
	stairs.configure(stair_actors,2000,2000)
	var upstairs: int = stairs.seed_container(Vector2i(260,228),1,2000,2000,{"water":1})
	check(upstairs > 0 and stairs.seal(), "floor fixture")
	check(not stairs.can_access(1,upstairs), "different floor blocked")
	check(stair_actors.sync_player_position(Vector2i(260,228),1) and stairs.take(1,upstairs,"water",1), "stair transition allows loot")
	var bounded = Containers.new()
	var bounded_actors = actors_at(Vector2i(32,32))
	bounded.configure(bounded_actors,1000,1000)
	for i in range(Containers.MAX_CONTAINERS):
		check(bounded.seed_container(Vector2i(32,32),0,1000,1000,{}) == i+1, "bounded allocation")
	check(bounded.seed_container(Vector2i(32,32),0,1000,1000,{}) == 0, "container hard limit")
	check(bounded.seal() and bounded.snapshot()["containers"].size() == Containers.MAX_CONTAINERS, "bounded sealed snapshot")
	print("OZ_SURVIVAL_CONTAINERS_TESTS: %d checks, %d failures" % [_checks,_failures])
	if _failures == 0:
		print("OZ_SURVIVAL_CONTAINERS_PASS")
	quit(0 if _failures == 0 else 1)
