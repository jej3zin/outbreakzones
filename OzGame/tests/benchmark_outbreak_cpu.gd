extends SceneTree
const Fixture = preload("res://performance/outbreak_population.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Codec = preload("res://outbreak/checkpoint_codec.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Sim = preload("res://outbreak/simulation.gd")
const WARMUP: int = 120
const SAMPLES: int = 600

func percentile(values: Array[float], fraction: float) -> float:
	return values[clampi(ceili(values.size() * fraction) - 1,0,values.size()-1)]

func metrics(values: Array[float]) -> Dictionary:
	values.sort()
	return {"samples":values.size(),"p50_ms":percentile(values,0.5),"p95_ms":percentile(values,0.95),
		"p99_ms":percentile(values,0.99),"max_ms":values[-1]}

func run_case(total: int) -> bool:
	var sim = Fixture.create(total)
	if sim == null:
		return false
	var ordinary: Array[float] = []
	var ai: Array[float] = []
	var regional: Array[float] = []
	var all: Array[float] = []
	var peak_active: int = 0
	var peak_brains: int = 0
	var min_active: int = Registry.MAX_ACTIVE
	for i in range(WARMUP + SAMPLES):
		var started := Time.get_ticks_usec()
		if not sim.tick(Vector2i.ZERO):
			return false
		var elapsed: float = float(Time.get_ticks_usec() - started) / 1000.0
		var active: int = sim.registry.active_ids().size()
		peak_active = maxi(peak_active,active)
		peak_brains = maxi(peak_brains,sim.controller.brain_count())
		if sim.registry.count() != total or active > Registry.MAX_ACTIVE or peak_brains > Registry.MAX_ENTITIES:
			return false
		if i >= WARMUP:
			min_active = mini(min_active,active)
			all.append(elapsed)
			var phase: int = sim.clock.tick_of_day()
			if phase % Sim.REGION_INTERVAL == 0:
				regional.append(elapsed)
			elif phase % Sim.AI_INTERVAL == 0:
				ai.append(elapsed)
			else:
				ordinary.append(elapsed)
	if peak_active != mini(total,Registry.MAX_ACTIVE) or min_active < 1 or peak_brains == 0:
		return false
	# Independent equal-work replay verifies deterministic final checkpoint.
	var replay = Fixture.create(total)
	if replay == null:
		return false
	for i in range(WARMUP + SAMPLES):
		if not replay.tick(Vector2i.ZERO):
			return false
	var state := Checkpoint.capture(sim.registry,sim.regions,sim.clock,sim.controller)
	var expected := Checkpoint.capture(replay.registry,replay.regions,replay.clock,replay.controller)
	if state.is_empty() or state != expected:
		return false
	var started := Time.get_ticks_usec()
	var record := Codec.encode(state,1)
	var encode_ms: float = float(Time.get_ticks_usec()-started)/1000.0
	started = Time.get_ticks_usec()
	var decoded := Codec.decode(record,1)
	var decode_ms: float = float(Time.get_ticks_usec()-started)/1000.0
	if decoded.get("state") != state:
		return false
	print("OZ_OUTBREAK_CPU_BASELINE ",JSON.stringify({"schema":1,"scope":"headless domain CPU wall time; no FPS claim",
		"records":total,"peak_active":peak_active,"min_sample_active":min_active,"peak_brains":peak_brains,
		"warmup":WARMUP,"ticks":SAMPLES,"all":metrics(all),"ordinary":metrics(ordinary),"ai":metrics(ai),"regional_ai":metrics(regional),
		"checkpoint_bytes":record.size(),"encode_ms":encode_ms,"decode_ms":decode_ms,
		"engine":Engine.get_version_info()["string"],"processor":OS.get_processor_name()}))
	return true

func _initialize() -> void:
	for total in [8,32,256]:
		if not run_case(total):
			push_error("Outbreak CPU benchmark contract failed: %d" % total)
			quit(1)
			return
	print("OZ_OUTBREAK_CPU_PASS")
	quit(0)
