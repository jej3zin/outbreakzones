extends RefCounted
## Schema 15: bounded fixed-width reservoir records over exact schema 14.
const Previous = preload("res://shelter/thermal_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/water_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 15
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 24
const ROW_SIZE: int = 24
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
	var rows: Array = split["collectors"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.WATER_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var fields: Array = [row["id"],row["installed_day"],row["reserve"],int(row["requested"])+2*int(row["enabled"]),row["last_collected"],row["last_used"]]
		for j in range(fields.size()):
			extra.encode_s32(i*ROW_SIZE+j*4,fields[j])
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
	if schema in [5,6,7,8,9,10,11,12,13,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.WATER_VERSION:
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
		var flags: int = body.decode_s32(offset+12)
		if flags < 0 or flags > 3:
			return {"status":"corrupt"}
		rows.append({"id":body.decode_s32(offset),"installed_day":body.decode_s32(offset+4),"reserve":body.decode_s32(offset+8),"requested":(flags&1)!=0,"enabled":(flags&2)!=0,"last_collected":body.decode_s32(offset+16),"last_used":body.decode_s32(offset+20)})
	var state: Dictionary = Checkpoint.combine(decoded["state"],rows)
	return {"status":"corrupt"} if state.is_empty() else {"status":"ok","generation":generation,"state":state}
