extends RefCounted
## Schema 25 contains per-base/item permissions and in-flight one-unit cargo.
const Previous = preload("res://shelter/auto_repair_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := 25
const HEADER := 24
const MARK_BYTES := 8
const CARGO_BYTES := 16
const DIGEST_SIZE := Previous.DIGEST_SIZE
const MAX_MARKS := Bases.MAX_BASES*10
const MAX_CARGO := Registry.MAX_ENTITIES-1
const MAX_BYTES := HEADER + MAX_MARKS*MARK_BYTES + MAX_CARGO*CARGO_BYTES + Previous.MAX_BYTES + DIGEST_SIZE

static func wrap(world: Dictionary,group: RefCounted,simulation: RefCounted,farm: RefCounted,maintenance: RefCounted) -> Dictionary:
	var payload := Previous.wrap(world,group,simulation,farm,maintenance)
	var data: Dictionary = maintenance.supply_checkpoint()
	if payload.is_empty() or (data["marks"].is_empty() and data["cargo"].is_empty()):
		return payload
	return {"schema":SCHEMA,"world":payload,"supply_marks":data["marks"],"cargo":data["cargo"]}

static func restore(state: Dictionary) -> Dictionary:
	if typeof(state.get("schema"))!=TYPE_INT:
		return {}
	if state["schema"]!=SCHEMA:
		return Previous.restore(state)
	if state.size()!=4 or typeof(state.get("world"))!=TYPE_DICTIONARY or typeof(state.get("supply_marks"))!=TYPE_ARRAY or typeof(state.get("cargo"))!=TYPE_ARRAY:
		return {}
	if typeof(state["world"].get("schema"))!=TYPE_INT or state["world"]["schema"] not in [20,21,22,23,24] or (state["supply_marks"].is_empty() and state["cargo"].is_empty()):
		return {}
	if state["supply_marks"].size()>MAX_MARKS or state["cargo"].size()>MAX_CARGO:
		return {}
	var session := Previous.restore(state["world"])
	if session.is_empty() or not session["maintenance"].restore_supply(state["supply_marks"],state["cargo"]):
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
	var marks: Array = state["supply_marks"]
	var cargo: Array = state["cargo"]
	var body := PackedByteArray()
	body.resize(HEADER+marks.size()*MARK_BYTES+cargo.size()*CARGO_BYTES)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,marks.size())
	body.encode_s32(20,cargo.size())
	var offset := HEADER
	for row in marks:
		body.encode_s32(offset,row["base"])
		body.encode_s32(offset+4,Maintenance.SUPPLY_ITEMS.find(row["item"]))
		offset+=MARK_BYTES
	for row in cargo:
		body.encode_s32(offset,row["worker"])
		body.encode_s32(offset+4,row["base"])
		body.encode_s32(offset+8,row["source"])
		body.encode_s32(offset+12,Maintenance.SUPPLY_ITEMS.find(row["item"]))
		offset+=CARGO_BYTES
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
	var marks_count := body.decode_s32(16)
	var cargo_count := body.decode_s32(20)
	if length<12+DIGEST_SIZE or length>Previous.MAX_BYTES or marks_count<0 or marks_count>MAX_MARKS or cargo_count<0 or cargo_count>MAX_CARGO or body.size()!=HEADER+MARK_BYTES*marks_count+CARGO_BYTES*cargo_count+length:
		return bad
	var marks: Array = []
	var cargo: Array = []
	var offset := HEADER
	for i in range(marks_count):
		var item := body.decode_s32(offset+4)
		if item<0 or item>=Maintenance.SUPPLY_ITEMS.size():
			return bad
		marks.append({"base":body.decode_s32(offset),"item":Maintenance.SUPPLY_ITEMS[item]})
		offset+=MARK_BYTES
	for i in range(cargo_count):
		var item := body.decode_s32(offset+12)
		if item<0 or item>=Maintenance.SUPPLY_ITEMS.size():
			return bad
		cargo.append({"worker":body.decode_s32(offset),"base":body.decode_s32(offset+4),"source":body.decode_s32(offset+8),"item":Maintenance.SUPPLY_ITEMS[item]})
		offset+=CARGO_BYTES
	var payload := Previous.decode(body.slice(offset),generation)
	if payload.get("status")!="ok":
		return bad
	var state := {"schema":SCHEMA,"world":payload["state"],"supply_marks":marks,"cargo":cargo}
	return bad if restore(state).is_empty() else {"status":"ok","generation":generation,"state":state}
