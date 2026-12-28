extends RefCounted
## Schema 38 adds public encounter coordinates and reported visits.
## Previous Living World schemas 29/30/31/32/33/34/35/36/37 remain read-only.
const Previous = preload("res://living/living_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Social = preload("res://living/social_state.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 38
const LEGACY_SURVEY := 37
const LEGACY_DISCOVERY := 36
const LEGACY_MIGRATION := 35
const LEGACY_MEMBERSHIP := 34
const LEGACY_REPORTS := 33
const LEGACY_DIRECTIONAL := 31
const LEGACY_SOCIAL := 30
const DIRECTORY := Previous.DIRECTORY
const DIGEST_SIZE := Previous.DIGEST_SIZE
const HEADER := 36
const PERSON_BYTES := 120
const SURVEY_PERSON_BYTES := 92
const DISCOVERY_PERSON_BYTES := 76
const MIGRATION_PERSON_BYTES := 72
const MEMBERSHIP_PERSON_BYTES := 56
const DIRECTIONAL_PERSON_BYTES := 40
const LINK_BYTES := 16
const LEADER_BYTES := 8
const MAX_BYTES := HEADER+Previous.MAX_BYTES+Registry.MAX_ENTITIES*PERSON_BYTES+Social.MAX_LINKS*LINK_BYTES+Bases.MAX_BASES*LEADER_BYTES+DIGEST_SIZE

static func _legacy(state: Dictionary) -> Dictionary:
	return {"schema":Previous.SCHEMA if state.get("schema") in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION,LEGACY_MEMBERSHIP,LEGACY_REPORTS] else Previous.LEGACY_LIVING,"world":state.get("world"),"independent":state.get("independent")}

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
	var old: bool = state.get("schema") in [Previous.SCHEMA,Previous.LEGACY_LIVING] and state.size()==3
	if not old and (state.get("schema") not in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION,LEGACY_MEMBERSHIP,LEGACY_REPORTS,LEGACY_DIRECTIONAL,LEGACY_SOCIAL] or state.size()!=4 or typeof(state.get("social"))!=TYPE_DICTIONARY):
		return {}
	var session := Previous.restore(state if old else _legacy(state))
	if session.is_empty():
		return {}
	var social := Social.new()
	if not social.configure(session["clock"],session["registry"],session["bases"],session["agriculture"].planting_orders()) or (not old and not social.restore(state["social"],state["schema"]==LEGACY_SOCIAL,state["schema"] in [LEGACY_DIRECTIONAL,LEGACY_REPORTS],state["schema"]==LEGACY_MEMBERSHIP,state["schema"]==LEGACY_MIGRATION,state["schema"]==LEGACY_DISCOVERY,state["schema"]==LEGACY_SURVEY)):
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
		for n in [row["id"],row["fear"],row["stress"]]+row["xp"]+[row["player_trust"],row["age_origin_day"],row["age_last_day"],row["household"],row["discontent"]]:
			body.encode_s32(offset,n)
			offset+=4
		body.encode_s64(offset,row["membership_tick"])
		body.encode_s32(offset+8,row["known_base"])
		body.encode_s32(offset+12,row["migration_target"])
		body.encode_s64(offset+16,row["migration_tick"])
		body.encode_s32(offset+24,row["community_lead"])
		body.encode_s32(offset+28,row["survey_phase"])
		body.encode_s32(offset+32,row["survey_sector"])
		body.encode_s64(offset+36,row["survey_tick"])
		body.encode_s32(offset+44,row["lead_pixel"].x)
		body.encode_s32(offset+48,row["lead_pixel"].y)
		body.encode_s64(offset+52,row["lead_tick"])
		body.encode_s32(offset+60,row["visit_base"])
		body.encode_s32(offset+64,row["visit_pixel"].x)
		body.encode_s32(offset+68,row["visit_pixel"].y)
		offset+=72
	for row in s["links"]:
		for n in [row["a"],row["b"],row["trust"],row["reverse"]]:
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
	if schema in [Previous.SCHEMA,Previous.LEGACY_LIVING]:
		return Previous.decode(record,generation)
	if schema not in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION,LEGACY_MEMBERSHIP,LEGACY_REPORTS,LEGACY_DIRECTIONAL,LEGACY_SOCIAL]:
		return {"status":"incompatible"}
	if body.size()<HEADER:
		return bad
	var length:=body.decode_s32(12)
	var persons:=body.decode_s32(16)
	var links:=body.decode_s32(20)
	var leaders:=body.decode_s32(24)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or persons<0 or persons>Registry.MAX_ENTITIES or links<0 or links>Social.MAX_LINKS or leaders<0 or leaders>Bases.MAX_BASES:
		return bad
	var person_bytes := 28 if schema==LEGACY_SOCIAL else (PERSON_BYTES if schema==SCHEMA else (SURVEY_PERSON_BYTES if schema==LEGACY_SURVEY else (DISCOVERY_PERSON_BYTES if schema==LEGACY_DISCOVERY else (MIGRATION_PERSON_BYTES if schema==LEGACY_MIGRATION else (MEMBERSHIP_PERSON_BYTES if schema==LEGACY_MEMBERSHIP else DIRECTIONAL_PERSON_BYTES)))))
	var link_bytes := 12 if schema==LEGACY_SOCIAL else LINK_BYTES
	if body.size()!=HEADER+persons*person_bytes+links*link_bytes+leaders*LEADER_BYTES+length:
		return bad
	var social:={"tick":body.decode_s64(28),"people":[],"links":[],"leaders":[]}
	var offset:=HEADER
	for i in range(persons):
		var xp: Array[int]=[]
		for j in range(Social.SKILLS.size()):
			xp.append(body.decode_s32(offset+12+j*4))
		social["people"].append({"id":body.decode_s32(offset),"fear":body.decode_s32(offset+4),"stress":body.decode_s32(offset+8),"xp":xp})
		if schema!=LEGACY_SOCIAL:
			social["people"][-1]["player_trust"]=body.decode_s32(offset+28)
			social["people"][-1]["age_origin_day"]=body.decode_s32(offset+32)
			social["people"][-1]["age_last_day"]=body.decode_s32(offset+36)
		if schema in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION,LEGACY_MEMBERSHIP]:
			social["people"][-1]["household"]=body.decode_s32(offset+40)
			social["people"][-1]["discontent"]=body.decode_s32(offset+44)
			social["people"][-1]["membership_tick"]=body.decode_s64(offset+48)
		if schema in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION]:
			social["people"][-1]["known_base"]=body.decode_s32(offset+56)
			social["people"][-1]["migration_target"]=body.decode_s32(offset+60)
			social["people"][-1]["migration_tick"]=body.decode_s64(offset+64)
		if schema in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY]:
			social["people"][-1]["community_lead"]=body.decode_s32(offset+72)
		if schema in [SCHEMA,LEGACY_SURVEY]:
			social["people"][-1]["survey_phase"]=body.decode_s32(offset+76)
			social["people"][-1]["survey_sector"]=body.decode_s32(offset+80)
			social["people"][-1]["survey_tick"]=body.decode_s64(offset+84)
		if schema==SCHEMA:
			social["people"][-1]["lead_pixel"]=Vector2i(body.decode_s32(offset+92),body.decode_s32(offset+96))
			social["people"][-1]["lead_tick"]=body.decode_s64(offset+100)
			social["people"][-1]["visit_base"]=body.decode_s32(offset+108)
			social["people"][-1]["visit_pixel"]=Vector2i(body.decode_s32(offset+112),body.decode_s32(offset+116))
		offset+=person_bytes
	for i in range(links):
		social["links"].append({"a":body.decode_s32(offset),"b":body.decode_s32(offset+4),"trust":body.decode_s32(offset+8)})
		if schema!=LEGACY_SOCIAL:
			social["links"][-1]["reverse"]=body.decode_s32(offset+12)
		offset+=link_bytes
	for i in range(leaders):
		social["leaders"].append({"base":body.decode_s32(offset),"leader":body.decode_s32(offset+4)})
		offset+=LEADER_BYTES
	var nested:=Previous.decode(body.slice(offset),generation)
	if nested.get("status")!="ok" or nested["state"].get("schema")!=(Previous.SCHEMA if schema in [SCHEMA,LEGACY_SURVEY,LEGACY_DISCOVERY,LEGACY_MIGRATION,LEGACY_MEMBERSHIP,LEGACY_REPORTS] else Previous.LEGACY_LIVING):
		return bad
	var state: Dictionary = nested["state"]
	state["schema"]=schema
	state["social"]=social
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
