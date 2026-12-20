extends RefCounted
const Previous = preload("res://shelter/treatment_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/community_checkpoint.gd")
const Board = preload("res://shelter/planting_orders.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const MAGIC := Previous.MAGIC
const SCHEMA := Checkpoint.SCHEMA
const DIGEST_SIZE := Previous.DIGEST_SIZE
const HEADER_SIZE := 24
const MEMBER_SIZE := 8
const ORDER_SIZE := 28
const MAX_BYTES := HEADER_SIZE + Previous.MAX_BYTES + Registry.MAX_ENTITIES * MEMBER_SIZE + Board.MAX_ORDERS * ORDER_SIZE + DIGEST_SIZE
const SEEDS := ["seed","seed_carrot","seed_corn"]

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if state.get("schema") == Previous.SCHEMA:
		return Previous.encode(state,generation)
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var payload := Previous.encode(state["world"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var members: Array = state["community"]["members"]
	var orders: Array = state["community"]["orders"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,payload.size())
	body.encode_s32(16,members.size())
	body.encode_s32(20,orders.size())
	body.append_array(payload)
	var offset := body.size()
	body.resize(offset + members.size()*MEMBER_SIZE + orders.size()*ORDER_SIZE)
	for member in members:
		body.encode_s32(offset,member["worker"])
		body.encode_s32(offset+4,member["base"])
		offset += MEMBER_SIZE
	for row in orders:
		var cell: Vector3i = row["cell"]
		var seed_index := SEEDS.find(row["seed"])
		if seed_index < 0:
			return PackedByteArray()
		body.encode_s32(offset,row["id"])
		body.encode_s32(offset+4,row["worker"])
		body.encode_s32(offset+8,row["base"])
		body.encode_s32(offset+12,cell.x)
		body.encode_s32(offset+16,cell.y)
		body.encode_s32(offset+20,seed_index)
		body.encode_s32(offset+24,Board.STATES.find(row["state"]))
		offset += ORDER_SIZE
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	var corrupt := {"status":"corrupt"}
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return corrupt
	var schema := record.decode_s32(4)
	if schema < SCHEMA:
		return Previous.decode(record,generation)
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation or Legacy.digest(body) != record.slice(body.size()):
		return corrupt
	if schema > SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return corrupt
	var length := body.decode_s32(12)
	var m := body.decode_s32(16)
	var n := body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or m < 0 or m > Registry.MAX_ENTITIES or n < 0 or n > Board.MAX_ORDERS:
		return corrupt
	var offset := HEADER_SIZE+length
	if body.size() != offset+m*MEMBER_SIZE+n*ORDER_SIZE:
		return corrupt
	var payload := Previous.decode(body.slice(HEADER_SIZE,offset),generation)
	if payload.get("status") == "incompatible":
		return {"status":"incompatible"}
	if payload.get("status") != "ok" or payload["state"].get("schema") != Previous.SCHEMA:
		return corrupt
	var members := []
	var orders := []
	for i in range(m):
		members.append({"worker":body.decode_s32(offset),"base":body.decode_s32(offset+4)})
		offset += MEMBER_SIZE
	for i in range(n):
		var seed_index := body.decode_s32(offset+20)
		var status := body.decode_s32(offset+24)
		if seed_index < 0 or seed_index >= SEEDS.size() or status < 0 or status >= Board.STATES.size():
			return corrupt
		orders.append({"id":body.decode_s32(offset),"worker":body.decode_s32(offset+4),"base":body.decode_s32(offset+8),
			"cell":Vector3i(body.decode_s32(offset+12),body.decode_s32(offset+16),0),"seed":SEEDS[seed_index],"state":Board.STATES[status]})
		offset += ORDER_SIZE
	var state := {"schema":SCHEMA,"world":payload["state"],"community":{"members":members,"orders":orders}}
	if Checkpoint.restore(state).is_empty():
		return corrupt
	return {"status":"ok","generation":generation,"state":state}
