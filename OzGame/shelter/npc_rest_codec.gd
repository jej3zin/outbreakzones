extends RefCounted
## Schema 21 is activated only when a resident actually begins resting.
## A prior schema 20 world stays byte-compatible until the feature is used.
const Previous = preload("res://shelter/npc_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 21
const HEADER := 20
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+Registry.MAX_ENTITIES*4+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation)
	if payload.is_empty() or not simulation.npc_rest_used():
		return payload
	return {"schema":SCHEMA,"world":payload,"sleepers":simulation.npc_rest_ids()}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or state["world"].get("schema") != Previous.SCHEMA or typeof(state.get("sleepers")) != TYPE_ARRAY:
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["simulation"].restore_npc_rest(state["sleepers"]):
		return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema") != SCHEMA:
		return Previous.encode(state,generation)
	if generation < 1 or generation > Legacy.MAX_GENERATION or restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var rows: Array = state["sleepers"]
	var body := PackedByteArray()
	body.resize(HEADER+rows.size()*4)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	for i in range(rows.size()):
		body.encode_s32(HEADER+4*i,rows[i])
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return bad
	var schema := record.decode_s32(4)
	if schema < SCHEMA:
		return Previous.decode(record,generation)
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation or Legacy.digest(body) != record.slice(body.size()):
		return bad
	if schema > SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER:
		return bad
	var length := body.decode_s32(12)
	var count := body.decode_s32(16)
	if length < 12+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Registry.MAX_ENTITIES or body.size() != HEADER+4*count+length:
		return bad
	var rows: Array[int] = []
	for i in range(count):
		rows.append(body.decode_s32(HEADER+4*i))
	var payload := Previous.decode(body.slice(HEADER+4*count),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"sleepers":rows}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
