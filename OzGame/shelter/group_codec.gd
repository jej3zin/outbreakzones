extends RefCounted
## Format 19 is only needed after the second companion. Keep old clients' records intact.
const Previous = preload("res://shelter/companion_codec.gd")
const Community = preload("res://shelter/community_codec.gd")
const Checkpoint = preload("res://shelter/community_checkpoint.gd")
const Civil = preload("res://shelter/companion.gd")
const Party = preload("res://shelter/survivor_group.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const SCHEMA := 19
const DIGEST_SIZE := Previous.DIGEST_SIZE
const HEADER := 16
const ENTRY := 12
const MAX_BYTES := maxi(Previous.MAX_BYTES,HEADER+Party.LIMIT*ENTRY+Community.MAX_BYTES+DIGEST_SIZE)

static func wrap(world: Dictionary,group: RefCounted) -> Dictionary:
	if world.is_empty() or not group.expanded:
		return Previous.wrap(world,group)
	var rows := []
	for civil in group.members.values():
		rows.append({"worker":civil.worker,"mode":Party.RALLY_MODE if group.rally.has(civil.worker) else int(civil.mode),"base":civil.destination})
	return {"schema":SCHEMA,"world":world,"group":rows}

static func restore(state: Dictionary) -> Dictionary:
	var group := Party.new()
	if state.get("schema") != SCHEMA:
		var prior := Previous.restore(state)
		if not prior.is_empty() and prior.has("escort"):
			group.add(prior["escort"])
			prior["escort"] = group
		return prior
	if typeof(state.get("schema")) != TYPE_INT or state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or state["world"].get("schema") != Community.SCHEMA:
		return {}
	if typeof(state.get("group")) != TYPE_ARRAY or state["group"].size() > Party.LIMIT:
		return {}
	var session := Checkpoint.restore(state["world"])
	if session.is_empty():
		return {}
	group.expanded = true
	group.used = true
	for row in state["group"]:
		if typeof(row) != TYPE_DICTIONARY or row.size() != 3:
			return {}
		for key in ["worker","mode","base"]:
			if typeof(row.get(key)) != TYPE_INT:
				return {}
		var id: int = row["worker"]
		var mode: int = row["mode"]
		var base: int = row["base"]
		var a: Dictionary = session["registry"].actor_view(id)
		if id == session["registry"].player_id() or group.members.has(id) or a.is_empty() or a["floor"] != 0 or a["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			return {}
		if mode < Civil.Mode.FOLLOW or mode > Party.RALLY_MODE or (base != 0) != (mode == Civil.Mode.RETURN):
			return {}
		if base != 0 and not session["bases"].base_view(base).get("claimed",false):
			return {}
		var civil := Civil.new()
		if mode == Party.RALLY_MODE:
			group.rally[id] = true
			mode = Civil.Mode.FOLLOW
		civil.set_order(id,mode,base)
		group.add(civil)
	session["escort"] = group
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema") != SCHEMA:
		return Previous.encode(state,generation)
	if restore(state).is_empty():
		return PackedByteArray()
	var payload := Community.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var body := PackedByteArray()
	body.resize(HEADER+state["group"].size()*ENTRY)
	body.encode_s32(0,Community.MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,state["group"].size())
	var offset := HEADER
	for row in state["group"]:
		for key in ["worker","mode","base"]:
			body.encode_s32(offset,row[key])
			offset += 4
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
	if record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return bad
	var schema := record.decode_s32(4)
	if schema < SCHEMA:
		return Previous.decode(record,generation)
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0) != Community.MAGIC or body.decode_s32(8) != generation or Legacy.digest(body) != record.slice(body.size()):
		return bad
	if schema > SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER:
		return bad
	var count := body.decode_s32(12)
	if count < 0 or count > Party.LIMIT or body.size() <= HEADER+ENTRY*count:
		return bad
	var rows := []
	var offset := HEADER
	for i in range(count):
		rows.append({"worker":body.decode_s32(offset),"mode":body.decode_s32(offset+4),"base":body.decode_s32(offset+8)})
		offset += ENTRY
	var payload := Community.decode(body.slice(offset),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"group":rows}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
