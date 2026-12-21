extends RefCounted
## Schema 26 persists a resident autonomy preset and local scouting policy,
## including explicitly paused initialized bases. Underlying permissions and
## physical cargo remain in the validated schema 20–25 envelope.
const Previous = preload("res://shelter/auto_supply_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 26
const HEADER := 24
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+8*Bases.MAX_BASES+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted,farm: RefCounted,maintenance: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation,farm,maintenance)
	var data: Dictionary=maintenance.autonomy_checkpoint()
	if payload.is_empty() or data["initialized"].is_empty():
		return payload
	return {"schema":SCHEMA,"world":payload,"initialized":data["initialized"],"scout_bases":data["scout_bases"]}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema"))!=TYPE_INT:
		return {}
	if state["schema"]!=SCHEMA:
		return Previous.restore(state)
	if state.size()!=4 or typeof(state.get("world"))!=TYPE_DICTIONARY or typeof(state.get("initialized"))!=TYPE_ARRAY or typeof(state.get("scout_bases"))!=TYPE_ARRAY:
		return {}
	if typeof(state["world"].get("schema"))!=TYPE_INT or state["world"]["schema"] not in [20,21,22,23,24,25] or state["initialized"].is_empty():
		return {}
	if state["initialized"].size()>Bases.MAX_BASES or state["scout_bases"].size()>state["initialized"].size():
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["maintenance"].restore_autonomy(state["initialized"],state["scout_bases"]):
		return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema")!=SCHEMA:
		return Previous.encode(state,generation)
	if generation<1 or generation>Legacy.MAX_GENERATION or restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var initialized: Array=state["initialized"]
	var scouts: Array=state["scout_bases"]
	var body:=PackedByteArray()
	body.resize(HEADER+4*(initialized.size()+scouts.size()))
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,initialized.size())
	body.encode_s32(20,scouts.size())
	var offset:=HEADER
	for id in initialized:
		body.encode_s32(offset,id)
		offset+=4
	for id in scouts:
		body.encode_s32(offset,id)
		offset+=4
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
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
	var scouts_count:=body.decode_s32(20)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or count<1 or count>Bases.MAX_BASES or scouts_count<0 or scouts_count>count or body.size()!=HEADER+4*(count+scouts_count)+length:
		return bad
	var offset:=HEADER
	var initialized: Array=[]
	var scouts: Array=[]
	for i in range(count):
		initialized.append(body.decode_s32(offset))
		offset+=4
	for i in range(scouts_count):
		scouts.append(body.decode_s32(offset))
		offset+=4
	var payload:=Previous.decode(body.slice(offset),generation)
	if payload.get("status")!="ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"initialized":initialized,"scout_bases":scouts}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
