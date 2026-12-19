extends RefCounted
## Explicit binary envelope: legacy schema-3 bytes + fixed Survival words + SHA-256.
## Separate profile; never deserialize arbitrary objects or trust save topology.
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Topology = preload("res://survival/play_checkpoint.gd")
const Checkpoint = preload("res://outbreak/session_checkpoint.gd")
const MAGIC: int = 0x4f5a5334
const SCHEMA: int = 4
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 20
const METER_WORDS: int = 10
const STOCK_WORDS: int = 21
const EXTRA_SIZE: int = (METER_WORDS + STOCK_WORDS) * 4
const MAX_BYTES: int = HEADER_SIZE + Legacy.MAX_BYTES + EXTRA_SIZE + DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or Topology.restore(state).is_empty():
		return PackedByteArray()
	var legacy: PackedByteArray = Legacy.encode(state["play"],generation)
	if legacy.is_empty():
		return PackedByteArray()
	var s: Dictionary = state["survival"]
	var n: Dictionary = s["needs"]
	var w: Dictionary = s["injuries"]
	var e: Dictionary = s["exposure"]
	var words: Array = [n["hunger"],n["thirst"],n["energy"],n["stamina"],w["observed_hp"],w["burden"],w["bleeding"],w["remainder"],e["body"],e["sanity"]]
	var pack: Dictionary = s["supplies"]["pack"]
	var inventories: Array = [pack]
	for row in s["supplies"]["containers"]:
		inventories.append(row["inventory"])
	for inventory in inventories:
		for id in inventory["counts"]:
			if id not in Topology.ITEM_IDS:
				return PackedByteArray()
		for id in Topology.ITEM_IDS:
			words.append(inventory["counts"].get(id,0))
	if words.size() != METER_WORDS + STOCK_WORDS:
		return PackedByteArray()
	var header := PackedByteArray()
	header.resize(HEADER_SIZE)
	header.encode_s32(0,MAGIC)
	header.encode_s32(4,SCHEMA)
	header.encode_s32(8,generation)
	header.encode_s32(12,Topology.VERSION)
	header.encode_s32(16,legacy.size())
	var extra := PackedByteArray()
	extra.resize(EXTRA_SIZE)
	for i in range(words.size()):
		extra.encode_s32(i*4,int(words[i]))
	header.append_array(legacy)
	header.append_array(extra)
	header.append_array(Legacy.digest(header))
	return header

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < HEADER_SIZE + EXTRA_SIZE + DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE):
		return {"status":"corrupt"}
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	if body.decode_s32(4) != SCHEMA or body.decode_s32(12) != Topology.VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	if length < 12 + DIGEST_SIZE or length > Legacy.MAX_BYTES or body.size() != HEADER_SIZE + length + EXTRA_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Legacy.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"corrupt"}
	var play: Dictionary = decoded["state"]
	if play.get("schema") != 3:
		return {"status":"corrupt"}
	# Build an independent candidate to derive trusted owner, cursor and topology.
	var world: Dictionary = Checkpoint.restore(play)
	if world.is_empty() or world["clock"].is_paused():
		return {"status":"corrupt"}
	var survival: RefCounted = Topology.build(world["clock"],world["registry"])
	if survival == null:
		return {"status":"corrupt"}
	var s: Dictionary = survival.snapshot()
	var offset: int = HEADER_SIZE+length
	var words: Array[int] = []
	for i in range(METER_WORDS+STOCK_WORDS):
		words.append(body.decode_s32(offset+i*4))
	var n: Dictionary = s["needs"]
	var w: Dictionary = s["injuries"]
	var e: Dictionary = s["exposure"]
	for i in range(4):
		n[["hunger","thirst","energy","stamina"][i]] = words[i]
	for i in range(4):
		w[["observed_hp","burden","bleeding","remainder"][i]] = words[i+4]
	e["body"] = words[8]
	e["sanity"] = words[9]
	var inventories: Array = [s["supplies"]["pack"]]
	for row in s["supplies"]["containers"]:
		inventories.append(row["inventory"])
	var cursor: int = METER_WORDS
	for inventory in inventories:
		var counts: Dictionary = {}
		for id in Topology.ITEM_IDS:
			var count: int = words[cursor]
			cursor += 1
			if count < 0:
				return {"status":"corrupt"}
			if count > 0:
				counts[id] = count
		inventory["counts"] = counts
	var state := {"schema":SCHEMA,"topology":Topology.VERSION,"play":play,"survival":s}
	if Topology.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
