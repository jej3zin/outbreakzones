extends RefCounted
## Schema 23: explicit agricultural authorizations, no queued jobs or
## resource reservations. Old schemas migrate with zero automatic cells.
const Previous = preload("res://shelter/npc_injury_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 23
const HEADER := 20
const ENTRY := 16
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+Farm.AUTO_MAX_CELLS*ENTRY+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted,farm: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation)
	if payload.is_empty() or not farm.auto_used():
		return payload
	return {"schema":SCHEMA,"world":payload,"auto_cells":farm.auto_checkpoint()}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT:
		return {}
	if state["schema"] != SCHEMA:
		return Previous.restore(state)
	if state.size()!=3 or typeof(state.get("world"))!=TYPE_DICTIONARY or typeof(state.get("auto_cells"))!=TYPE_ARRAY:
		return {}
	if typeof(state["world"].get("schema"))!=TYPE_INT or state["world"]["schema"] not in [20,21,22]:
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["agriculture"].restore_auto_cells(state["auto_cells"]):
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
	var rows: Array = state["auto_cells"]
	var body := PackedByteArray()
	body.resize(HEADER+rows.size()*ENTRY)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	var offset := HEADER
	for row in rows:
		var fields := [row["base"],row["cell"].x,row["cell"].y,Crops.SEED_IDS.find(row["seed"])]
		for value in fields:
			body.encode_s32(offset,value)
			offset += 4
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
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or count<0 or count>Farm.AUTO_MAX_CELLS or body.size()!=HEADER+ENTRY*count+length:
		return bad
	var rows: Array = []
	var offset := HEADER
	for i in range(count):
		var seed := body.decode_s32(offset+12)
		if seed<0 or seed>=Crops.SEED_IDS.size():
			return bad
		rows.append({"base":body.decode_s32(offset),"cell":Vector3i(body.decode_s32(offset+4),body.decode_s32(offset+8),0),"seed":Crops.SEED_IDS[seed]})
		offset += ENTRY
	var payload := Previous.decode(body.slice(offset),generation)
	if payload.get("status")!="ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"auto_cells":rows}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
