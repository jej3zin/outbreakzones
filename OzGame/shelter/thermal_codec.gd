extends RefCounted
## Schema 14: sparse fixed-width records over schema 13, bounded before decode.
const Previous = preload("res://shelter/food_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/thermal_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 14
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const LOT_SIZE: int = 20
const FRIDGE_SIZE: int = 8
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Checkpoint.MAX_LOTS*LOT_SIZE+Bases.MAX_BASES*FRIDGE_SIZE+DIGEST_SIZE

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA:
		return PackedByteArray()
	var split: Dictionary = Checkpoint.split(state)
	if split.is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(split["legacy"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var lots: Array = split["lots"]
	var fridges: Array = split["fridges"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.THERMAL_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,lots.size())
	body.encode_s32(24,fridges.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(lots.size()*LOT_SIZE+fridges.size()*FRIDGE_SIZE)
	for i in range(lots.size()):
		var lot: Dictionary = lots[i]
		var offset: int = i*LOT_SIZE
		var fields: Array = [lot["slot"],lot["item"],lot["units"],lot["count"],lot["resident"]]
		for j in range(fields.size()):
			extra.encode_s32(offset+j*4,fields[j])
	for i in range(fridges.size()):
		var offset: int = lots.size()*LOT_SIZE+i*FRIDGE_SIZE
		extra.encode_s32(offset,fridges[i]["id"])
		extra.encode_s32(offset+4,fridges[i]["flags"])
	body.append_array(extra)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE) or body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	var schema: int = body.decode_s32(4)
	if schema in [5,6,7,8,9,10,11,12,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.THERMAL_VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	var fridge_count: int = body.decode_s32(24)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Checkpoint.MAX_LOTS or fridge_count < 0 or fridge_count > Bases.MAX_BASES or body.size() != HEADER_SIZE+length+count*LOT_SIZE+fridge_count*FRIDGE_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var lots: Array = []
	var start: int = HEADER_SIZE+length
	for i in range(count):
		var offset: int = start+i*LOT_SIZE
		lots.append({"slot":body.decode_s32(offset),"item":body.decode_s32(offset+4),"units":body.decode_s32(offset+8),"count":body.decode_s32(offset+12),"resident":body.decode_s32(offset+16)})
	var fridges: Array = []
	for i in range(fridge_count):
		var offset: int = start+count*LOT_SIZE+i*FRIDGE_SIZE
		fridges.append({"id":body.decode_s32(offset),"flags":body.decode_s32(offset+4)})
	var state: Dictionary = Checkpoint.combine(decoded["state"],lots,fridges)
	return {"status":"corrupt"} if state.is_empty() else {"status":"ok","generation":generation,"state":state}
