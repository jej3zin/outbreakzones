extends RefCounted
## Explicit bounded little-endian int32 format. No Variant/object deserialization.
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const MAGIC: int = 0x4f5a4f31
const SCHEMA: int = 1
const AI_SCHEMA: int = 2
const PLAYER_SCHEMA: int = 3
const PLAYER_WORDS: int = 4
const AI_HEADER_WORDS: int = 5
const AI_WORDS: int = 7
const HEADER_WORDS: int = 25
const ENTITY_WORDS: int = 10
const REGION_COUNT: int = (Terrain.MAX_CHUNK - Terrain.MIN_CHUNK + 1) * (Terrain.MAX_CHUNK - Terrain.MIN_CHUNK + 1)
const REGION_WORDS: int = 3
const DIGEST_SIZE: int = 32
const MAX_GENERATION: int = 99999999
const MAX_BYTES: int = (HEADER_WORDS + Registry.MAX_ENTITIES * ENTITY_WORDS + REGION_COUNT * REGION_WORDS + AI_HEADER_WORDS + Registry.MAX_ENTITIES * AI_WORDS + PLAYER_WORDS) * 4 + DIGEST_SIZE

static func digest(body: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(body)
	return hash.finish()

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > MAX_GENERATION:
		return PackedByteArray()
	var session := Checkpoint.restore(state)
	if session.is_empty():
		return PackedByteArray()
	var clean := Checkpoint.capture(session["registry"], session["regions"], session["clock"], session.get("controller"), session.get("player", {}))
	var r: Dictionary = clean["registry"]
	var g: Dictionary = clean["regions"]
	var clock: Dictionary = clean["clock"]
	var center: Vector2i = r["center"]
	var combat: Array = r["combat"]
	var words: Array = [MAGIC, clean["schema"], generation, r["entities"].size(), clock["day_index"], clock["tick_of_day"],
		int(clean["paused"]), center.x, center.y, int(r["has_center"]), r["seed"], r["chance"]]
	words.append_array(r["durations"])
	words.append(int(not combat.is_empty()))
	words.append_array([0, 0, 0, 0] if combat.is_empty() else combat)
	words.append_array(g["policy"])
	for e in r["entities"]:
		var p: Vector2i = e["pixel"]
		var infection: Dictionary = e["infection"]
		words.append_array([e["id"], p.x, p.y, e["floor"], e["state"], e["health"], e["cooldown"],
			infection["stage"], infection["remaining"], infection["rng_state"]])
	for region in g["regions"]:
		words.append_array([region["era"], region["services"], region["order"]])
	if clean["schema"] >= AI_SCHEMA:
		var ai: Dictionary = clean["ai"]
		words.append_array(ai["policy"])
		words.append(ai["brains"].size())
		for row in ai["brains"]:
			var intent: Dictionary = row["intent"]
			var target: Vector2i = intent["target"]
			words.append_array([row["id"], intent["state"], int(intent["has_target"]), target.x, target.y, intent["floor"], intent["memory_remaining"]])
	if clean["schema"] == PLAYER_SCHEMA:
		var player: Dictionary = clean["player"]
		var position: Vector2 = player["position"]
		var bits := PackedByteArray()
		bits.resize(8)
		bits.encode_float(0, position.x)
		bits.encode_float(4, position.y)
		words.append_array([player["id"], bits.decode_s32(0), bits.decode_s32(4), player["zoom"]])
	var body := PackedByteArray()
	body.resize(words.size() * 4)
	for i in range(words.size()):
		body.encode_s32(i * 4, int(words[i]))
	body.append_array(digest(body))
	return body

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > MAX_GENERATION or record.size() < 12 + DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status": "corrupt"}
	var body := record.slice(0, record.size() - DIGEST_SIZE)
	if digest(body) != record.slice(record.size() - DIGEST_SIZE):
		return {"status": "corrupt"}
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status": "corrupt"}
	var schema := body.decode_s32(4)
	if schema != SCHEMA and schema != AI_SCHEMA and schema != PLAYER_SCHEMA:
		return {"status": "incompatible"}
	if body.size() < HEADER_WORDS * 4:
		return {"status": "corrupt"}
	var count := body.decode_s32(12)
	if count < 0 or count > Registry.MAX_ENTITIES:
		return {"status": "corrupt"}
	var base_words: int = HEADER_WORDS + count * ENTITY_WORDS + REGION_COUNT * REGION_WORDS
	if schema == SCHEMA and body.size() != base_words * 4:
		return {"status": "corrupt"}
	if schema >= AI_SCHEMA:
		if body.size() < (base_words + AI_HEADER_WORDS) * 4:
			return {"status": "corrupt"}
		var brain_count := body.decode_s32((base_words + 4) * 4)
		var extra: int = PLAYER_WORDS if schema == PLAYER_SCHEMA else 0
		if brain_count < 0 or brain_count > count or body.size() != (base_words + AI_HEADER_WORDS + brain_count * AI_WORDS + extra) * 4:
			return {"status": "corrupt"}
	var words: Array[int] = []
	for i in range(0, body.size(), 4):
		words.append(body.decode_s32(i))
	for flag in [words[6], words[9], words[16]]:
		if flag != 0 and flag != 1:
			return {"status": "corrupt"}
	var durations: Array = words.slice(12, 16)
	var combat: Array = words.slice(17, 21)
	if words[16] == 0:
		if combat != [0, 0, 0, 0]:
			return {"status": "corrupt"}
		combat = []
	var rows: Array = []
	var cursor: int = HEADER_WORDS
	for i in range(count):
		var pixel := Vector2i(words[cursor + 1], words[cursor + 2])
		rows.append({"id": words[cursor], "pixel": pixel, "chunk": Terrain.chunk_at(Vector2(pixel)),
			"floor": words[cursor + 3], "state": words[cursor + 4], "health": words[cursor + 5],
			"cooldown": words[cursor + 6], "infection": {"schema": 1, "durations": durations.duplicate(),
			"chance": words[11], "stage": words[cursor + 7], "remaining": words[cursor + 8], "rng_state": words[cursor + 9]}})
		cursor += ENTITY_WORDS
	var regions: Array = []
	for y in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
		for x in range(Terrain.MIN_CHUNK, Terrain.MAX_CHUNK + 1):
			regions.append({"chunk": Vector2i(x, y), "era": words[cursor], "services": words[cursor + 1], "order": words[cursor + 2]})
			cursor += REGION_WORDS
	var state := {"schema": schema, "paused": words[6] == 1,
		"clock": {"schema": 1, "day_index": words[4], "tick_of_day": words[5]},
		"registry": {"schema": 1, "durations": durations, "chance": words[11], "seed": words[10],
			"combat": combat, "center": Vector2i(words[7], words[8]), "has_center": words[9] == 1,
			"next_id": count + 1, "entities": rows},
		"regions": {"schema": 1, "policy": words.slice(21, 25), "regions": regions}}
	if schema >= AI_SCHEMA:
		var ai_policy: Array = words.slice(cursor, cursor + 4)
		var brain_count: int = words[cursor + 4]
		cursor += AI_HEADER_WORDS
		var brains: Array = []
		for i in range(brain_count):
			if words[cursor + 2] != 0 and words[cursor + 2] != 1:
				return {"status": "corrupt"}
			brains.append({"id": words[cursor], "intent": {"state": words[cursor + 1], "has_target": words[cursor + 2] == 1,
				"target": Vector2i(words[cursor + 3], words[cursor + 4]), "floor": words[cursor + 5], "memory_remaining": words[cursor + 6]}})
			cursor += AI_WORDS
		state["ai"] = {"schema": 1, "policy": ai_policy, "brains": brains}
	if schema == PLAYER_SCHEMA:
		var bits := PackedByteArray()
		bits.resize(8)
		bits.encode_s32(0, words[cursor + 1])
		bits.encode_s32(4, words[cursor + 2])
		state["player"] = {"id": words[cursor], "position": Vector2(bits.decode_float(0), bits.decode_float(4)), "zoom": words[cursor + 3]}
	if Checkpoint.restore(state).is_empty():
		return {"status": "corrupt"}
	return {"status": "ok", "generation": generation, "state": state}
