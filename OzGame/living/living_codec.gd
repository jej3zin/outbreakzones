extends RefCounted
## Schema 32 wraps Shelter through R7d. Legacy Living World 29 is read-only.
## Its claim rows are distinct from Shelter 29 report rows.
const Previous = preload("res://shelter/scout_report_codec.gd")
const LegacyShelter = preload("res://shelter/expedition_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Bases = preload("res://shelter/base_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 32
const LEGACY_LIVING := 29
const HEADER := 20
const ROW_BYTES := 8
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_BYTES := HEADER+ROW_BYTES*Bases.MAX_BASES+Previous.MAX_BYTES+DIGEST_SIZE
const DIRECTORY := "user://living-world-play/v1"
# The L01 scenario always creates these permanent founding claims. A future
# scenario with dynamic communities will extend/version this contract.
const FOUNDERS := [{"base":1,"founder":10},{"base":2,"founder":13}]

static func wrap(payload: Dictionary,bases: RefCounted) -> Dictionary:
	if payload.is_empty():
		return {}
	return {"schema":SCHEMA,"world":payload,"independent":bases.independent_checkpoint()}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema")) != TYPE_INT or state["schema"] not in [SCHEMA,LEGACY_LIVING] or state.size() != 3 or typeof(state.get("world")) != TYPE_DICTIONARY or typeof(state.get("independent")) != TYPE_ARRAY:
		return {}
	if state["independent"] != FOUNDERS:
		return {}
	var schema: Variant = state["world"].get("schema")
	var old: bool = state["schema"] == LEGACY_LIVING
	if typeof(schema) != TYPE_INT or schema < 17 or schema > (LegacyShelter.SCHEMA if old else Previous.SCHEMA):
		return {}
	var session: Dictionary = LegacyShelter.restore(state["world"]) if old else Previous.restore(state["world"])
	if session.is_empty() or not session["agriculture"].has_community_board() or not session["bases"].restore_independent(state["independent"]):
		return {}
	var board: RefCounted = session["agriculture"].planting_orders()
	var party: RefCounted = session.get("escort")
	for row in state["independent"]:
		var base: int = row["base"]
		var founder: int = row["founder"]
		var founder_state: int = session["registry"].actor_view(founder)["state"]
		if not session["maintenance"].autonomy_initialized(base) or (founder_state in [Registry.State.ROUTINE,Registry.State.FLEE] and board.member_base(founder) != base):
			return {}
		if party != null:
			for member in board.members_at(base):
				if party.members.has(member):
					return {}
			for member in party.members.values():
				if member.destination == base:
					return {}
	return session

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA or restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var rows: Array = state["independent"]
	var body := PackedByteArray()
	body.resize(HEADER+rows.size()*ROW_BYTES)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,rows.size())
	var offset := HEADER
	for row in rows:
		body.encode_s32(offset,row["base"])
		body.encode_s32(offset+4,row["founder"])
		offset += ROW_BYTES
	body.append_array(payload)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var bad := {"status":"corrupt"}
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return bad
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation or Legacy.digest(body) != record.slice(body.size()):
		return bad
	var schema := body.decode_s32(4)
	if schema not in [SCHEMA,LEGACY_LIVING]:
		return {"status":"incompatible"}
	if body.size() < HEADER:
		return bad
	var length := body.decode_s32(12)
	var count := body.decode_s32(16)
	if length < 12+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 1 or count > Bases.MAX_BASES or body.size() != HEADER+ROW_BYTES*count+length:
		return bad
	var rows := []
	var offset := HEADER
	for i in range(count):
		rows.append({"base":body.decode_s32(offset),"founder":body.decode_s32(offset+4)})
		offset += ROW_BYTES
	var payload: Dictionary = LegacyShelter.decode(body.slice(offset),generation) if schema == LEGACY_LIVING else Previous.decode(body.slice(offset),generation)
	if payload.get("status") != "ok":
		return bad
	var state := {"schema":schema,"world":payload["state"],"independent":rows}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
