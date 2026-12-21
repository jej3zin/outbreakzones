extends RefCounted
const Previous = preload("res://shelter/auto_farm_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 24
const HEADER := 20
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+4*Bases.MAX_BASES+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted,farm: RefCounted,maintenance: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation,farm)
	var ids: Array = maintenance.repair_checkpoint()
	if payload.is_empty() or ids.is_empty():
		return payload
	return {"schema":SCHEMA,"world":payload,"repair_bases":ids}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size()!=3 or typeof(state.get("world"))!=TYPE_DICTIONARY or typeof(state.get("repair_bases"))!=TYPE_ARRAY:
		return {}
	if state["world"].get("schema") not in [20,21,22,23] or state["repair_bases"].is_empty():
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["maintenance"].restore_repair_bases(state["repair_bases"]):
		return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema") != SCHEMA:
		return Previous.encode(state,generation)
	if generation<1 or generation>Legacy.MAX_GENERATION or restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var ids: Array = state["repair_bases"]
	var body := PackedByteArray()
	body.resize(HEADER+4*ids.size())
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,ids.size())
	for i in range(ids.size()):
		body.encode_s32(HEADER+4*i,ids[i])
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
	if generation<1 or generation>Legacy.MAX_GENERATION or record.size()<12+DIGEST_SIZE or record.size()>MAX_BYTES:
		return bad
	var schema := record.decode_s32(4)
	if schema<SCHEMA:
		return Previous.decode(record,generation)
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0)!=MAGIC or body.decode_s32(8)!=generation or Legacy.digest(body)!=record.slice(body.size()):
		return bad
	if schema>SCHEMA:
		return {"status":"incompatible"}
	if body.size()<HEADER:
		return bad
	var length := body.decode_s32(12)
	var count := body.decode_s32(16)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or count<1 or count>Bases.MAX_BASES or body.size()!=HEADER+4*count+length:
		return bad
	var ids: Array = []
	for i in range(count):
		ids.append(body.decode_s32(HEADER+4*i))
	var payload := Previous.decode(body.slice(HEADER+4*count),generation)
	if payload.get("status")!="ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"repair_bases":ids}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
