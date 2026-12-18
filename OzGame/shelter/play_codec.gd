extends RefCounted
## H04b: bounded binary schema 5. No object deserialization.
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const World = preload("res://outbreak/session_checkpoint.gd")
const Checkpoint = preload("res://shelter/play_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Construction = preload("res://shelter/construction.gd")
const MAGIC: int = 0x4f5a5335
const SCHEMA: int = 5
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 24
const METER_WORDS: int = 10
const ITEM_IDS: Array[String] = ["food","water","bandage","cloth","wood","stone","scrap"]
const KINDS: Array[String] = ["barricade","wall","gate"]
const STOCK_WORDS: int = 28
const EXTRA_SIZE: int = (METER_WORDS+STOCK_WORDS)*4
const ROW_SIZE: int = 20
const MAX_BYTES: int = HEADER_SIZE+Legacy.MAX_BYTES+EXTRA_SIZE+Construction.MAX_STRUCTURES*ROW_SIZE+DIGEST_SIZE

static func _cell_key(cell: Vector3i) -> int:
	return (cell.y-Placement.MIN_CELL)*64+cell.x-Placement.MIN_CELL

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("topology") != Policy.VERSION or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var legacy: PackedByteArray = Legacy.encode(state["play"],generation)
	if legacy.is_empty():
		return PackedByteArray()
	var s: Dictionary = state["survival"]
	var n: Dictionary = s["needs"]
	var w: Dictionary = s["injuries"]
	var e: Dictionary = s["exposure"]
	var words: Array = [n["hunger"],n["thirst"],n["energy"],n["stamina"],w["observed_hp"],w["burden"],w["bleeding"],w["remainder"],e["body"],e["sanity"]]
	var inventories: Array = [s["supplies"]["pack"]]
	for row in s["supplies"]["containers"]:
		inventories.append(row["inventory"])
	for inventory in inventories:
		for id in inventory["counts"]:
			if id not in ITEM_IDS:
				return PackedByteArray()
		for id in ITEM_IDS:
			words.append(inventory["counts"].get(id,0))
	if words.size() != METER_WORDS+STOCK_WORDS:
		return PackedByteArray()
	var rows: Dictionary = state["structures"]
	var order: Dictionary = {}
	for cell in rows:
		order[_cell_key(cell)] = cell
	var keys: Array = order.keys()
	keys.sort()
	var header := PackedByteArray()
	header.resize(HEADER_SIZE)
	header.encode_s32(0,MAGIC)
	header.encode_s32(4,SCHEMA)
	header.encode_s32(8,generation)
	header.encode_s32(12,Policy.VERSION)
	header.encode_s32(16,legacy.size())
	header.encode_s32(20,keys.size())
	var extra := PackedByteArray()
	extra.resize(EXTRA_SIZE+keys.size()*ROW_SIZE)
	for i in range(words.size()):
		extra.encode_s32(i*4,int(words[i]))
	for i in range(keys.size()):
		var cell: Vector3i = order[keys[i]]
		var row: Dictionary = rows[cell]
		var offset: int = EXTRA_SIZE+i*ROW_SIZE
		extra.encode_s32(offset,cell.x)
		extra.encode_s32(offset+4,cell.y)
		extra.encode_s32(offset+8,KINDS.find(row["kind"]))
		extra.encode_s32(offset+12,row["hp"])
		extra.encode_s32(offset+16,1 if row["open"] else 0)
	header.append_array(legacy)
	header.append_array(extra)
	header.append_array(Legacy.digest(header))
	return header

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < HEADER_SIZE+EXTRA_SIZE+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE):
		return {"status":"corrupt"}
	if body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	if body.decode_s32(4) != SCHEMA or body.decode_s32(12) != Policy.VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < 12+DIGEST_SIZE or length > Legacy.MAX_BYTES or count < 0 or count > Construction.MAX_STRUCTURES:
		return {"status":"corrupt"}
	if body.size() != HEADER_SIZE+length+EXTRA_SIZE+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Legacy.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok" or decoded["state"].get("schema") != 3:
		return {"status":"corrupt"}
	var play: Dictionary = decoded["state"]
	var world: Dictionary = World.restore(play)
	if world.is_empty() or world["clock"].is_paused():
		return {"status":"corrupt"}
	var survival: RefCounted = Policy.build(world["clock"],world["registry"])
	if survival == null:
		return {"status":"corrupt"}
	var s: Dictionary = survival.snapshot()
	var offset: int = HEADER_SIZE+length
	var words: Array[int] = []
	for i in range(METER_WORDS+STOCK_WORDS):
		words.append(body.decode_s32(offset+i*4))
	for i in range(4):
		s["needs"][["hunger","thirst","energy","stamina"][i]] = words[i]
		s["injuries"][["observed_hp","burden","bleeding","remainder"][i]] = words[i+4]
	s["exposure"]["body"] = words[8]
	s["exposure"]["sanity"] = words[9]
	var inventories: Array = [s["supplies"]["pack"]]
	for row in s["supplies"]["containers"]:
		inventories.append(row["inventory"])
	var cursor: int = METER_WORDS
	for inventory in inventories:
		var counts: Dictionary = {}
		for id in ITEM_IDS:
			var quantity: int = words[cursor]
			cursor += 1
			if quantity < 0:
				return {"status":"corrupt"}
			if quantity > 0:
				counts[id] = quantity
		inventory["counts"] = counts
	var structures: Dictionary = {}
	var previous: int = -1
	for i in range(count):
		var start: int = offset+EXTRA_SIZE+i*ROW_SIZE
		var cell := Vector3i(body.decode_s32(start),body.decode_s32(start+4),0)
		var kind: int = body.decode_s32(start+8)
		var hp: int = body.decode_s32(start+12)
		var opened: int = body.decode_s32(start+16)
		if cell.x < Placement.MIN_CELL or cell.x > Placement.MAX_CELL or cell.y < Placement.MIN_CELL or cell.y > Placement.MAX_CELL:
			return {"status":"corrupt"}
		var key: int = _cell_key(cell)
		if key <= previous or kind < 0 or kind >= KINDS.size() or opened not in [0,1]:
			return {"status":"corrupt"}
		previous = key
		structures[cell] = {"kind":KINDS[kind],"hp":hp,"open":opened == 1}
	var state := {"schema":SCHEMA,"topology":Policy.VERSION,"play":play,"survival":s,"structures":structures}
	if Checkpoint.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
