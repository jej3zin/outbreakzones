extends RefCounted
## Schema 12: bounded fixed-width extension of the unmodified schema-11 bytes.
const Previous = preload("res://shelter/seed_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/variety_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Crops = preload("res://shelter/crop_catalog.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 12
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const ITEMS: Array[String] = ["food","water","bandage","cloth","wood","stone","scrap","seed","seed_carrot","seed_corn"]
const FIXED_SIZE: int = 80
const BASE_ROW_SIZE: int = 12
const PLOT_ROW_SIZE: int = 36
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+FIXED_SIZE+Bases.MAX_BASES*BASE_ROW_SIZE+Farm.MAX_PLOTS*PLOT_ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA:
		return PackedByteArray()
	var split: Dictionary = Checkpoint.split(state)
	if split.is_empty():
		return PackedByteArray()
	for item in split["source"]:
		if item not in ITEMS:
			return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(split["legacy"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var bases: Array = split["base_seeds"]
	var plots: Array = split["plots"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.VARIETY_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,bases.size())
	body.encode_s32(24,plots.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(FIXED_SIZE+bases.size()*BASE_ROW_SIZE+plots.size()*PLOT_ROW_SIZE)
	for i in range(10):
		extra.encode_s32(i*4,split["amounts"][i])
		extra.encode_s32(40+i*4,split["source"].get(ITEMS[i],0))
	for i in range(bases.size()):
		var offset: int = FIXED_SIZE+i*BASE_ROW_SIZE
		extra.encode_s32(offset,bases[i]["id"])
		extra.encode_s32(offset+4,bases[i]["carrot"])
		extra.encode_s32(offset+8,bases[i]["corn"])
	for i in range(plots.size()):
		var row: Dictionary = plots[i]
		var cell: Vector3i = row["cell"]
		var offset: int = FIXED_SIZE+bases.size()*BASE_ROW_SIZE+i*PLOT_ROW_SIZE
		var fields: Array = [cell.x,cell.y,cell.z,row["base_id"],row["growth"],row["moisture"],row["dry_days"],row["planted_day"],Crops.SEED_IDS.find(row["seed_id"])]
		for j in range(fields.size()):
			extra.encode_s32(offset+j*4,fields[j])
	body.append_array(extra)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray, generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE) or body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	var schema: int = body.decode_s32(4)
	if schema in [5,6,7,8,9,10,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.VARIETY_VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var base_count: int = body.decode_s32(20)
	var plot_count: int = body.decode_s32(24)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or base_count < 0 or base_count > Bases.MAX_BASES or plot_count < 0 or plot_count > Farm.MAX_PLOTS or body.size() != HEADER_SIZE+length+FIXED_SIZE+base_count*BASE_ROW_SIZE+plot_count*PLOT_ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var start: int = HEADER_SIZE+length
	var amounts: Array = []
	var source: Dictionary = {}
	for i in range(10):
		amounts.append(body.decode_s32(start+i*4))
		var quantity: int = body.decode_s32(start+40+i*4)
		if quantity < 0:
			return {"status":"corrupt"}
		if quantity > 0:
			source[ITEMS[i]] = quantity
	var bases: Array = []
	for i in range(base_count):
		var offset: int = start+FIXED_SIZE+i*BASE_ROW_SIZE
		bases.append({"id":body.decode_s32(offset),"carrot":body.decode_s32(offset+4),"corn":body.decode_s32(offset+8)})
	var plots: Array = []
	for i in range(plot_count):
		var offset: int = start+FIXED_SIZE+base_count*BASE_ROW_SIZE+i*PLOT_ROW_SIZE
		var species: int = body.decode_s32(offset+32)
		if species < 0 or species >= Crops.SEED_IDS.size():
			return {"status":"corrupt"}
		plots.append({"cell":Vector3i(body.decode_s32(offset),body.decode_s32(offset+4),body.decode_s32(offset+8)),"base_id":body.decode_s32(offset+12),"growth":body.decode_s32(offset+16),"moisture":body.decode_s32(offset+20),"dry_days":body.decode_s32(offset+24),"planted_day":body.decode_s32(offset+28),"seed_id":Crops.SEED_IDS[species]})
	var state: Dictionary = Checkpoint.combine(decoded["state"],amounts,source,bases,plots)
	if state.is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
