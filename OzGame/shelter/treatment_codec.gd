extends RefCounted
## Schema 16: a bounded fixed-width treatment extension over exact schema 15.
const Previous = preload("res://shelter/water_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/treatment_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 16
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 24
const ROW_SIZE: int = 20
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Bases.MAX_BASES*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA:
		return PackedByteArray()
	var split: Dictionary = Checkpoint.split(state)
	if split.is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(split["legacy"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var rows: Array = split["treatments"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.TREATMENT_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var offset: int = i*ROW_SIZE
		extra.encode_s32(offset,row["id"])
		extra.encode_s64(offset+4,row["installed_tick"])
		extra.encode_s64(offset+12,row["ready_tick"])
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
	if schema in [5,6,7,8,9,10,11,12,13,14,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.TREATMENT_VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Bases.MAX_BASES or body.size() != HEADER_SIZE+length+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var rows: Array = []
	for i in range(count):
		var offset: int = HEADER_SIZE+length+i*ROW_SIZE
		rows.append({"id":body.decode_s32(offset),"installed_tick":body.decode_s64(offset+4),"ready_tick":body.decode_s64(offset+12)})
	var state: Dictionary = Checkpoint.combine(decoded["state"],rows)
	return {"status":"corrupt"} if state.is_empty() else {"status":"ok","generation":generation,"state":state}
