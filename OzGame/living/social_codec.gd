extends RefCounted
## Schema 30: wraps immutable schema 29, adds bounded fixed-size social rows.
## Schema 29 is decoded unchanged; its deterministic social seed is created
## only when restoring, and only a new immutable generation uses schema 30.
const Previous = preload("res://living/living_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Social = preload("res://living/social_state.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 30
const DIRECTORY := Previous.DIRECTORY
const DIGEST_SIZE := Previous.DIGEST_SIZE
const HEADER := 36
const PERSON_BYTES := 28
const LINK_BYTES := 12
const LEADER_BYTES := 8
const MAX_BYTES := HEADER+Previous.MAX_BYTES+Registry.MAX_ENTITIES*PERSON_BYTES+Social.MAX_LINKS*LINK_BYTES+Bases.MAX_BASES*LEADER_BYTES+DIGEST_SIZE

static func _legacy(state: Dictionary) -> Dictionary:
	return {"schema":Previous.SCHEMA,"world":state.get("world"),"independent":state.get("independent")}

static func wrap(payload: Dictionary,bases: RefCounted,social: RefCounted) -> Dictionary:
	var state:=Previous.wrap(payload,bases)
	if state.is_empty() or social==null:
		return {}
	state["schema"]=SCHEMA
	state["social"]=social.checkpoint()
	return state

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema"))!=TYPE_INT:
		return {}
	var old: bool = state.get("schema")==Previous.SCHEMA and state.size()==3
	if not old and (state.get("schema")!=SCHEMA or state.size()!=4 or typeof(state.get("social"))!=TYPE_DICTIONARY):
		return {}
	var session := Previous.restore(state if old else _legacy(state))
	if session.is_empty():
		return {}
	var social := Social.new()
	if not social.configure(session["clock"],session["registry"],session["bases"],session["agriculture"].planting_orders()) or (not old and not social.restore(state["social"])):
		return {}
	if not session["simulation"].attach_social(social):
		return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if generation<1 or generation>Legacy.MAX_GENERATION or state.get("schema")!=SCHEMA or restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(_legacy(state),generation)
	if payload.is_empty():
		return PackedByteArray()
	var s: Dictionary = state["social"]
	var body := PackedByteArray()
	body.resize(HEADER+PERSON_BYTES*s["people"].size()+LINK_BYTES*s["links"].size()+LEADER_BYTES*s["leaders"].size())
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,s["people"].size())
	body.encode_s32(20,s["links"].size())
	body.encode_s32(24,s["leaders"].size())
	body.encode_s64(28,s["tick"])
	var offset:=HEADER
	for row in s["people"]:
		for n in [row["id"],row["fear"],row["stress"]]+row["xp"]:
			body.encode_s32(offset,n)
			offset+=4
	for row in s["links"]:
		for n in [row["a"],row["b"],row["trust"]]:
			body.encode_s32(offset,n)
			offset+=4
	for row in s["leaders"]:
		body.encode_s32(offset,row["base"])
		body.encode_s32(offset+4,row["leader"])
		offset+=LEADER_BYTES
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
	if generation<1 or generation>Legacy.MAX_GENERATION or record.size()<12+DIGEST_SIZE or record.size()>MAX_BYTES:
		return bad
	var body:=record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0)!=MAGIC or body.decode_s32(8)!=generation or Legacy.digest(body)!=record.slice(body.size()):
		return bad
	var schema:=body.decode_s32(4)
	if schema==Previous.SCHEMA:
		return Previous.decode(record,generation)
	if schema!=SCHEMA:
		return {"status":"incompatible"}
	if body.size()<HEADER:
		return bad
	var length:=body.decode_s32(12)
	var persons:=body.decode_s32(16)
	var links:=body.decode_s32(20)
	var leaders:=body.decode_s32(24)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or persons<0 or persons>Registry.MAX_ENTITIES or links<0 or links>Social.MAX_LINKS or leaders<0 or leaders>Bases.MAX_BASES:
		return bad
	if body.size()!=HEADER+persons*PERSON_BYTES+links*LINK_BYTES+leaders*LEADER_BYTES+length:
		return bad
	var social:={"tick":body.decode_s64(28),"people":[],"links":[],"leaders":[]}
	var offset:=HEADER
	for i in range(persons):
		var xp: Array[int]=[]
		for j in range(Social.SKILLS.size()):
			xp.append(body.decode_s32(offset+12+j*4))
		social["people"].append({"id":body.decode_s32(offset),"fear":body.decode_s32(offset+4),"stress":body.decode_s32(offset+8),"xp":xp})
		offset+=PERSON_BYTES
	for i in range(links):
		social["links"].append({"a":body.decode_s32(offset),"b":body.decode_s32(offset+4),"trust":body.decode_s32(offset+8)})
		offset+=LINK_BYTES
	for i in range(leaders):
		social["leaders"].append({"base":body.decode_s32(offset),"leader":body.decode_s32(offset+4)})
		offset+=LEADER_BYTES
	var nested:=Previous.decode(body.slice(offset),generation)
	if nested.get("status")!="ok":
		return bad
	var state: Dictionary = nested["state"]
	state["schema"]=SCHEMA
	state["social"]=social
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
