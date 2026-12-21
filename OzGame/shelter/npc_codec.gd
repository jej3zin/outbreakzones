extends RefCounted
## Schema 20: complete preceding Shelter world plus bounded NPC physiology.
const Previous = preload("res://shelter/group_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const MAGIC := Previous.Community.MAGIC
const SCHEMA := 20
const DIGEST_SIZE := Legacy.DIGEST_SIZE
const HEADER := 28
const ENTRY := 48
const MAX_BYTES := HEADER + Previous.MAX_BYTES + Registry.MAX_ENTITIES*ENTRY + DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group)
	var npc: Dictionary = simulation.npc_needs_checkpoint()
	if payload.is_empty() or npc.is_empty():
		return {}
	return {"schema":SCHEMA,"world":payload,"npc":npc}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or typeof(state.get("npc")) != TYPE_DICTIONARY:
		return {}
	var schema: Variant = state["world"].get("schema")
	if typeof(schema) != TYPE_INT or schema < 16 or schema >= SCHEMA:
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["simulation"].restore_npc_needs(state["npc"]):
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
	var rows: Array = state["npc"]["records"]
	var body := PackedByteArray()
	body.resize(HEADER+rows.size()*ENTRY)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	body.encode_s64(20,state["npc"]["tick"])
	var offset := HEADER
	for row in rows:
		body.encode_s32(offset,row["id"])
		body.encode_s64(offset+4,row["tick"])
		var fields := [row["hunger"],row["thirst"],row["energy"],row["stamina"],row["intent"],row["pixel"].x,row["pixel"].y,row["floor"],1 if row["active"] else 0]
		for i in range(fields.size()):
			body.encode_s32(offset+12+4*i,fields[i])
		offset += ENTRY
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
	var rows := []
	var offset := HEADER
	for i in range(count):
		var active := body.decode_s32(offset+44)
		if active not in [0,1]:
			return bad
		rows.append({"id":body.decode_s32(offset),"tick":body.decode_s64(offset+4),"hunger":body.decode_s32(offset+12),"thirst":body.decode_s32(offset+16),
			"energy":body.decode_s32(offset+20),"stamina":body.decode_s32(offset+24),"intent":body.decode_s32(offset+28),
			"pixel":Vector2i(body.decode_s32(offset+32),body.decode_s32(offset+36)),"floor":body.decode_s32(offset+40),"active":active == 1})
		offset += ENTRY
	var payload := Previous.decode(body.slice(offset),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"npc":{"tick":body.decode_s64(20),"records":rows}}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
