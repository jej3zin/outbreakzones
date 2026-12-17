extends RefCounted
## Exported executable fixture. Never writes to the normal profile.
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://survival/play_codec.gd")
const Session = preload("res://survival/session.gd")

static func finish(world: Node2D, mode: String, ok: bool) -> void:
	if ok:
		print("OZ_SURVIVAL_NATIVE_PASS ",mode)
	else:
		push_error("OZ_SURVIVAL_NATIVE_FAIL " + mode)
	world.get_tree().quit(0 if ok else 2)

static func run(world: Node2D, mode: String) -> void:
	var path := OS.get_environment("OZ_SURVIVAL_PLAY_FIXTURE")
	if DisplayServer.get_name() != "headless" or not path.is_absolute_path() or not path.get_file().begins_with("oz-survival-play-fixture-") or world.get("_survival") == null:
		finish(world,mode,false)
		return
	var dir := DirAccess.open(path)
	if dir == null:
		finish(world,mode,false)
		return
	var store = Store.new(path,Codec)
	world.set("_outbreak_store",store)
	if mode == "write":
		if not dir.get_files().is_empty() or not dir.get_directories().is_empty():
			finish(world,mode,false)
			return
		var survival: RefCounted = world.get("_survival")
		if not survival.take(1,"food",2) or not survival.take(1,"water",1) or not survival.take(1,"bandage",1):
			finish(world,mode,false)
			return
		for i in range(60):
			if not survival.step(Session.Activity.WALK,200,true,false,false):
				finish(world,mode,false)
				return
		if not survival.consume("food") or not world.simulation().registry.apply_survival_damage(1,20) or not survival.observe_hit() or not survival.bandage():
			finish(world,mode,false)
			return
		var a: Dictionary = world.capture_play_state()
		world._handle_save_action("save")
		if a.is_empty() or store.load_latest().get("state") != a:
			finish(world,mode,false)
			return
		for i in range(30):
			if not survival.step(Session.Activity.REST,200,true,false,false):
				finish(world,mode,false)
				return
		var b: Dictionary = world.capture_play_state()
		world._handle_save_action("save")
		var latest: Dictionary = store.load_latest()
		finish(world,mode,not b.is_empty() and latest.get("generation") == 2 and latest.get("state") == b)
		return
	var result: Dictionary = store.load_latest()
	if result.get("status") != "ok":
		finish(world,mode,false)
		return
	var saved: Dictionary = result["state"]
	var generation: int = 1 if mode == "recover" else 2
	if mode not in ["read","recover"] or result["generation"] != generation or result.get("recovered",false) != (mode == "recover"):
		finish(world,mode,false)
		return
	world._handle_save_action("load")
	var actual: Dictionary = world.capture_play_state()
	var ok: bool = actual == saved and actual["survival"]["supplies"]["pack"]["counts"] == {"food":1,"water":1} and world.simulation().registry.actor_view(1)["health"] == 80
	finish(world,mode,ok)
