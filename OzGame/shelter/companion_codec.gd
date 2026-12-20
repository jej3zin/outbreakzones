extends RefCounted
## Schema 18 only after first recruitment. Save the agreement, not the menu or navigation.
const Previous = preload("res://shelter/community_codec.gd")
const Checkpoint = preload("res://shelter/community_checkpoint.gd")
const Companion = preload("res://shelter/companion.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const SCHEMA := 18
const HEADER := 24
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+Previous.MAX_BYTES+DIGEST_SIZE

static func wrap(world: Dictionary, escort: RefCounted) -> Dictionary:
	if world.is_empty() or not escort.used:
		return world
	return {"schema":SCHEMA,"world":world,"worker":escort.worker,"mode":int(escort.mode),"base":escort.destination}

static func restore(state: Dictionary) -> Dictionary:
	if state.get("schema") != SCHEMA:
		return Checkpoint.restore(state)
	if state.size() != 5 or typeof(state.get("world")) != TYPE_DICTIONARY or state["world"].get("schema") != Previous.SCHEMA:
		return {}
	for key in ["schema","worker","mode","base"]:
		if typeof(state.get(key)) != TYPE_INT:
			return {}
	var world := Checkpoint.restore(state["world"])
	if world.is_empty():
		return {}
	var id: int = state["worker"]
	var mode: int = state["mode"]
	var base: int = state["base"]
	if mode < 0 or mode >= Companion.LABEL.size() or (id == 0) != (mode == Companion.Mode.FREE):
		return {}
	if (base != 0) != (mode == Companion.Mode.RETURN) or (base != 0 and not world["bases"].base_view(base).get("claimed",false)):
		return {}
	if id != 0:
		var actor: Dictionary = world["registry"].actor_view(id)
		if id == world["registry"].player_id() or actor.is_empty() or actor["floor"] != 0 or actor["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			return {}
	var escort := Companion.new()
	escort.set_order(id,mode,base)
	world["escort"] = escort
	return world

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema") != SCHEMA:
		return Previous.encode(state,generation)
	if restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var body := PackedByteArray()
	body.resize(HEADER)
	var fields := [Previous.MAGIC,SCHEMA,generation,state["worker"],state["mode"],state["base"]]
	for i in range(fields.size()):
		body.encode_s32(i*4,fields[i])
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
	if body.decode_s32(0) != Previous.MAGIC or body.decode_s32(8) != generation or Legacy.digest(body) != record.slice(body.size()):
		return bad
	if schema > SCHEMA:
		return {"status":"incompatible"}
	if body.size() <= HEADER:
		return bad
	var payload := Previous.decode(body.slice(HEADER),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"worker":body.decode_s32(12),"mode":body.decode_s32(16),"base":body.decode_s32(20)}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
