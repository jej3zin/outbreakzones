extends RefCounted
## Schema 22: sparse persistent NPC wounds. Legacy saves retain existing HP
## but do not invent unknown historical bleeding. No downgrade once activated.
const Previous = preload("res://shelter/npc_rest_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 22
const HEADER := 28
const ENTRY := 16
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+Registry.MAX_ENTITIES*ENTRY+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation)
	if payload.is_empty() or not simulation.npc_injury_used():
		return payload
	var injuries: Dictionary = simulation.npc_injury_checkpoint()
	return {} if injuries.is_empty() else {"schema":SCHEMA,"world":payload,"injuries":injuries}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or typeof(state.get("injuries")) != TYPE_DICTIONARY:
		return {}
	if typeof(state["world"].get("schema")) != TYPE_INT or state["world"]["schema"] not in [20,21]:
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["simulation"].restore_npc_injuries(state["injuries"]):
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
	var rows: Array = state["injuries"]["records"]
	var body := PackedByteArray()
	body.resize(HEADER+rows.size()*ENTRY)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	body.encode_s64(20,state["injuries"]["tick"])
	var offset := HEADER
	for row in rows:
		for key in ["id","burden","bleeding","remainder"]:
			body.encode_s32(offset,row[key])
			offset += 4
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
	if length < 12+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Registry.MAX_ENTITIES or body.size() != HEADER+ENTRY*count+length:
		return bad
	var rows: Array = []
	var offset := HEADER
	for i in range(count):
		var row := {}
		for key in ["id","burden","bleeding","remainder"]:
			row[key] = body.decode_s32(offset)
			offset += 4
		rows.append(row)
	var payload := Previous.decode(body.slice(offset),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"injuries":{"tick":body.decode_s64(20),"records":rows}}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
