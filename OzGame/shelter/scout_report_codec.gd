extends RefCounted
## Schema 29: individual, timestamped second-hand reports (R7d).
const Previous = preload("res://shelter/expedition_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Memory = preload("res://shelter/scout_memory.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 29
const HEADER := 20
const ROW_BYTES := 44
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+ROW_BYTES*Memory.MAX_REPORT_ROWS+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted,farm: RefCounted,maintenance: RefCounted) -> Dictionary:
	var payload:=Previous.wrap(world,group,simulation,farm,maintenance)
	var rows: Array=maintenance.scout_report_checkpoint()
	if payload.is_empty() or rows.is_empty():
		return payload
	return {"schema":SCHEMA,"world":payload,"reports":rows}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema"))!=TYPE_INT:
		return {}
	if state["schema"]!=SCHEMA:
		return Previous.restore(state)
	if state.size()!=3 or typeof(state.get("world"))!=TYPE_DICTIONARY or typeof(state.get("reports"))!=TYPE_ARRAY or state["reports"].is_empty() or state["reports"].size()>Memory.MAX_REPORT_ROWS or state["world"].get("schema") not in [27,28]:
		return {}
	var session:=Previous.restore(state["world"])
	if session.is_empty() or not session["maintenance"].restore_scout_reports(state["reports"]):
		return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema")!=SCHEMA:
		return Previous.encode(state,generation)
	if generation<1 or generation>Legacy.MAX_GENERATION or restore(state).is_empty():
		return PackedByteArray()
	var payload:=Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var rows: Array=state["reports"]
	var body:=PackedByteArray()
	body.resize(HEADER+ROW_BYTES*rows.size())
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	var offset:=HEADER
	for row in rows:
		body.encode_s32(offset,row["worker"])
		body.encode_s32(offset+4,row["sender"])
		body.encode_s32(offset+8,row["kind"])
		body.encode_s32(offset+12,row["pixel"].x)
		body.encode_s32(offset+16,row["pixel"].y)
		body.encode_s32(offset+20,row["value"])
		body.encode_s32(offset+24,row["mask"])
		body.encode_s64(offset+28,row["tick"])
		body.encode_s64(offset+36,row["received"])
		offset+=ROW_BYTES
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad:={"status":"corrupt"}
	if generation<1 or generation>Legacy.MAX_GENERATION or record.size()<12+DIGEST_SIZE or record.size()>MAX_BYTES:
		return bad
	var schema:=record.decode_s32(4)
	if schema<SCHEMA:
		return Previous.decode(record,generation)
	var body:=record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0)!=MAGIC or body.decode_s32(8)!=generation or Legacy.digest(body)!=record.slice(body.size()):
		return bad
	if schema>SCHEMA:
		return {"status":"incompatible"}
	if body.size()<HEADER:
		return bad
	var length:=body.decode_s32(12)
	var count:=body.decode_s32(16)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or count<1 or count>Memory.MAX_REPORT_ROWS or body.size()!=HEADER+ROW_BYTES*count+length:
		return bad
	var rows: Array=[]
	var offset:=HEADER
	for i in range(count):
		rows.append({"worker":body.decode_s32(offset),"sender":body.decode_s32(offset+4),"kind":body.decode_s32(offset+8),"pixel":Vector2i(body.decode_s32(offset+12),body.decode_s32(offset+16)),"value":body.decode_s32(offset+20),"mask":body.decode_s32(offset+24),"tick":body.decode_s64(offset+28),"received":body.decode_s64(offset+36)})
		offset+=ROW_BYTES
	var payload:=Previous.decode(body.slice(offset),generation)
	if payload.get("status")!="ok":
		return bad
	var state:={"schema":SCHEMA,"world":payload["state"],"reports":rows}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
