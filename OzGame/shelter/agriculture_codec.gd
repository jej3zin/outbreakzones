extends RefCounted
## Schema 10: fixed-width bounded crop records plus complete schema 9.
const Previous = preload("res://shelter/power_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/agriculture_checkpoint.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 10
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const ROW_SIZE: int = 32
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Farm.MAX_PLOTS*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(state["power_state"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var farm: Dictionary = state["agriculture"]
	var rows: Array = farm["plots"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Farm.SCHEMA)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.encode_s32(24,farm["day"])
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var cell: Vector3i = row["cell"]
		var offset: int = i*ROW_SIZE
		for j in range(8):
			extra.encode_s32(offset+j*4,[cell.x,cell.y,cell.z,row["base_id"],row["growth"],row["moisture"],row["dry_days"],row["planted_day"]][j])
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
	if schema in [5,6,7,8,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Farm.SCHEMA:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Farm.MAX_PLOTS or body.size() != HEADER_SIZE+length+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var rows: Array = []
	for i in range(count):
		var offset: int = HEADER_SIZE+length+i*ROW_SIZE
		rows.append({"cell":Vector3i(body.decode_s32(offset),body.decode_s32(offset+4),body.decode_s32(offset+8)),"base_id":body.decode_s32(offset+12),"growth":body.decode_s32(offset+16),"moisture":body.decode_s32(offset+20),"dry_days":body.decode_s32(offset+24),"planted_day":body.decode_s32(offset+28)})
	var state := {"schema":SCHEMA,"power_state":decoded["state"],"agriculture":{"schema":Farm.SCHEMA,"day":body.decode_s32(24),"plots":rows}}
	if Checkpoint.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
