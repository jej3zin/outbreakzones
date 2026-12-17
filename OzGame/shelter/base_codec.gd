extends RefCounted
## Schema 6 extends the immutable Shelter profile without rewriting schema 5.
const Previous = preload("res://shelter/play_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/base_checkpoint.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 6
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const ROW_SIZE: int = 20
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Bases.MAX_BASES*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	# Only write schema 6. Migration from schema 5 is explicit via restore/capture.
	if generation < 1 or generation > Legacy.MAX_GENERATION or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(state["shelter"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var territory: Dictionary = state["territory"]
	var rows: Array = territory["bases"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Bases.SCHEMA)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.encode_s32(24,territory["active_id"])
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var bounds: Rect2i = row["bounds"]
		var offset: int = i*ROW_SIZE
		extra.encode_s32(offset,bounds.position.x)
		extra.encode_s32(offset+4,bounds.position.y)
		extra.encode_s32(offset+8,bounds.size.x)
		extra.encode_s32(offset+12,bounds.size.y)
		extra.encode_s32(offset+16,1 if row["claimed"] else 0)
	body.append_array(extra)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE):
		return {"status":"corrupt"}
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	var schema: int = body.decode_s32(4)
	if schema == Previous.SCHEMA:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Bases.SCHEMA:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+Previous.EXTRA_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Bases.MAX_BASES:
		return {"status":"corrupt"}
	if body.size() != HEADER_SIZE+length+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	var rows: Array = []
	for i in range(count):
		var offset: int = HEADER_SIZE+length+i*ROW_SIZE
		var claimed: int = body.decode_s32(offset+16)
		if claimed not in [0,1]:
			return {"status":"corrupt"}
		var bounds := Rect2i(body.decode_s32(offset),body.decode_s32(offset+4),body.decode_s32(offset+8),body.decode_s32(offset+12))
		rows.append({"id":i+1,"bounds":bounds,"claimed":claimed == 1})
	var state: Dictionary = {"schema":SCHEMA,"shelter":decoded["state"],"territory":{"schema":Bases.SCHEMA,"next_id":count+1,"active_id":body.decode_s32(24),"bases":rows}}
	if Checkpoint.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
