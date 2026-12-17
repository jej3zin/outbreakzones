extends SceneTree
const Preview = preload("res://outbreak/outbreak.tscn")
const Topology = preload("res://survival/play_checkpoint.gd")
const Codec = preload("res://survival/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Session = preload("res://survival/session.gd")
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
	var scene = Preview.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.get_node("Actors/Player").set_physics_process(false)
	var sim = scene.simulation()
	var survival: RefCounted = Topology.build(sim.clock,sim.registry)
	check(survival != null, "trusted topology")
	check(survival.take(1,"food",1) and survival.take(1,"water",1) and survival.take(1,"bandage",1), "real loot")
	for i in range(60):
		check(survival.step(Session.Activity.WALK,200,true,false,false), "activity")
	check(survival.consume("food"), "real consumption")
	check(sim.registry.apply_survival_damage(1,15) and survival.observe_hit() and survival.bandage(), "treated injury")
	var play: Dictionary = scene.capture_play_state()
	var state: Dictionary = Topology.capture(play,survival)
	check(not state.is_empty() and state["schema"] == 4, "composite capture")
	var bytes: PackedByteArray = Codec.encode(state,1)
	check(not bytes.is_empty() and Codec.decode(bytes,1).get("state") == state, "exact roundtrip")
	check(Codec.decode(bytes,2)["status"] == "corrupt", "generation mismatch")
	check(Legacy.decode(Legacy.encode(play,1),1).get("state") == play, "legacy unchanged")
	var corrupt: PackedByteArray = bytes.duplicate()
	corrupt[Codec.HEADER_SIZE] = corrupt[Codec.HEADER_SIZE] ^ 1
	check(Codec.decode(corrupt,1)["status"] == "corrupt", "digest rejects corruption")
	var forged: PackedByteArray = bytes.slice(0,bytes.size()-Codec.DIGEST_SIZE)
	forged.encode_s32(Codec.HEADER_SIZE+forged.decode_s32(16)+4*Codec.METER_WORDS,-1)
	forged.append_array(Legacy.digest(forged))
	check(Codec.decode(forged,1)["status"] == "corrupt", "invalid stock even with matching digest")
	var bad: Dictionary = state.duplicate(true)
	bad["survival"]["supplies"]["containers"][0]["pixel"] = Vector2i(33,32)
	check(Codec.encode(bad,1).is_empty(), "untrusted topology rejected")
	bad = state.duplicate(true)
	bad["survival"]["needs"]["tick"] += 1
	check(Codec.encode(bad,1).is_empty(), "cursor mismatch rejected")
	var directory := ProjectSettings.globalize_path("user://oz-survival-fixture-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,Codec)
	check(store.load_latest()["status"] == "missing" and store.save(state).get("generation") == 1, "first disk generation")
	check(store.save(play)["status"] == "invalid", "legacy state not accepted in survival profile")
	check(survival.step(Session.Activity.REST,200,true,false,false), "next tick")
	var second: Dictionary = Topology.capture(scene.capture_play_state(),survival)
	check(store.save(second).get("generation") == 2 and store.load_latest().get("state") == second, "latest generation")
	var file := FileAccess.open(directory.path_join("outbreak-00000002.ozsave"),FileAccess.WRITE)
	if file != null:
		file.store_buffer(PackedByteArray([1,2,3]))
		file.close()
	check(file != null and store.load_latest().get("state") == state and store.load_latest().get("recovered",false), "recover prior complete generation")
	var restored: Dictionary = Topology.restore(store.load_latest()["state"])
	check(not restored.is_empty() and restored["survival"].snapshot() == state["survival"], "disk restores all domains")
	check(restored["survival"].step(Session.Activity.REST,200,true,false,false) and restored["survival"].snapshot() == second["survival"], "continuation")
	scene.queue_free()
	await process_frame
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_SURVIVAL_DISK_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SURVIVAL_DISK_PASS")
	quit(0 if failures == 0 else 1)
