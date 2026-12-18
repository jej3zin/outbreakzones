extends RefCounted
## Schema 9 stores power rows in explicit fixed-width integer records.
const Previous = preload("res://shelter/reinforcement_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/power_checkpoint.gd")
const Power = preload("res://shelter/base_power.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 9
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const ROW_SIZE: int = 24
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Bases.MAX_BASES*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(state["reinforcement_state"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var power: Dictionary = state["power"]
	var rows: Array = power["grids"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Power.SCHEMA)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.encode_s32(24,power["slot"])
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var offset: int = i*ROW_SIZE
		var flags: int = (1 if row["requested"] else 0) | (2 if row["enabled"] else 0) | (4 if row["served"] else 0)
		extra.encode_s32(offset,row["id"])
		extra.encode_s32(offset+4,row["installed"])
		extra.encode_s32(offset+8,row["active"])
		extra.encode_s32(offset+12,row["charge"])
		extra.encode_s32(offset+16,row["generated"])
		extra.encode_s32(offset+20,flags)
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
	if schema in [5,6,7,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Power.SCHEMA:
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
		var flags: int = body.decode_s32(offset+20)
		if flags < 0 or flags > 7:
			return {"status":"corrupt"}
		rows.append({"id":body.decode_s32(offset),"installed":body.decode_s32(offset+4),"active":body.decode_s32(offset+8),"charge":body.decode_s32(offset+12),"generated":body.decode_s32(offset+16),"requested":(flags & 1) != 0,"enabled":(flags & 2) != 0,"served":(flags & 4) != 0})
	var state := {"schema":SCHEMA,"reinforcement_state":decoded["state"],"power":{"schema":Power.SCHEMA,"slot":body.decode_s32(24),"grids":rows}}
	if Checkpoint.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
