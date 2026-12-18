extends RefCounted
## Schema 11: immutable schema-10 payload and a bounded, fixed-width catalog extension.
const Previous = preload("res://shelter/agriculture_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/seed_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 11
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 24
const ITEMS: Array[String] = ["food","water","bandage","cloth","wood","stone","scrap","seed"]
const FIXED_SIZE: int = 48 # 4 seed amounts + 8 independent source amounts
const ROW_SIZE: int = 8
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+FIXED_SIZE+Bases.MAX_BASES*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA:
		return PackedByteArray()
	var split: Dictionary = Checkpoint.split(state)
	if split.is_empty():
		return PackedByteArray()
	# Explicit versioned order: a future catalog item must never be dropped.
	for item in split["source"]:
		if item not in ITEMS:
			return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(split["legacy"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var base_seeds: Array = split["base_seeds"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.SEED_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,base_seeds.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(FIXED_SIZE+base_seeds.size()*ROW_SIZE)
	for i in range(4):
		extra.encode_s32(i*4,split["amounts"][i])
	for i in range(ITEMS.size()):
		extra.encode_s32(16+i*4,split["source"].get(ITEMS[i],0))
	for i in range(base_seeds.size()):
		var offset: int = FIXED_SIZE+i*ROW_SIZE
		extra.encode_s32(offset,base_seeds[i]["id"])
		extra.encode_s32(offset+4,base_seeds[i]["amount"])
	body.append_array(extra)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE) or body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	var schema: int = body.decode_s32(4)
	if schema in [5,6,7,8,9,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.SEED_VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Bases.MAX_BASES or body.size() != HEADER_SIZE+length+FIXED_SIZE+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var start: int = HEADER_SIZE+length
	var amounts: Array = []
	for i in range(4):
		amounts.append(body.decode_s32(start+i*4))
	var source: Dictionary = {}
	for i in range(ITEMS.size()):
		var quantity: int = body.decode_s32(start+16+i*4)
		if quantity < 0:
			return {"status":"corrupt"}
		if quantity > 0:
			source[ITEMS[i]] = quantity
	var base_seeds: Array = []
	for i in range(count):
		var offset: int = start+FIXED_SIZE+i*ROW_SIZE
		base_seeds.append({"id":body.decode_s32(offset),"amount":body.decode_s32(offset+4)})
	var state: Dictionary = Checkpoint.combine(decoded["state"],amounts,source,base_seeds)
	if state.is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
