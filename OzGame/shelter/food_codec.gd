extends RefCounted
## Schema 13 stores fixed-width, bounded freshness lots over schema 12.
const Previous = preload("res://shelter/variety_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/food_checkpoint.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Foods = preload("res://survival/food_catalog.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 13
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 24
const ROW_SIZE: int = (1+Foods.BUCKET_COUNT)*4
const MAX_ROWS: int = Checkpoint.MAX_SLOT+1
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+MAX_ROWS*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary,generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or state.get("schema") != SCHEMA:
		return PackedByteArray()
	var split: Dictionary = Checkpoint.split(state)
	if split.is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(split["legacy"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var rows: Array = split["rows"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Policy.FOOD_VERSION)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var offset: int = i*ROW_SIZE
		extra.encode_s32(offset,row["slot"])
		offset += 4
		for id in Foods.IDS:
			for amount in row["lots"].get(id,Foods.empty_lots(id)):
				extra.encode_s32(offset,amount)
				offset += 4
	body.append_array(extra)
	body.append_array(Legacy.digest(body))
	return body

static func decode(record: PackedByteArray,generation: int) -> Dictionary:
	if generation < 1 or generation > Legacy.MAX_GENERATION or record.size() < 12+DIGEST_SIZE or record.size() > MAX_BYTES:
		return {"status":"corrupt"}
	var body := record.slice(0,record.size()-DIGEST_SIZE)
	if Legacy.digest(body) != record.slice(record.size()-DIGEST_SIZE) or body.decode_s32(0) != MAGIC or body.decode_s32(8) != generation:
		return {"status":"corrupt"}
	var schema: int = body.decode_s32(4)
	if schema in [5,6,7,8,9,10,11,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Policy.FOOD_VERSION:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > MAX_ROWS or body.size() != HEADER_SIZE+length+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var rows: Array = []
	for i in range(count):
		var offset: int = HEADER_SIZE+length+i*ROW_SIZE
		var slot: int = body.decode_s32(offset)
		offset += 4
		var lots: Dictionary = {}
		for id in Foods.IDS:
			var buckets: Array = []
			var positive: bool = false
			for j in range(Foods.DAYS[id]):
				var amount: int = body.decode_s32(offset)
				if amount < 0:
					return {"status":"corrupt"}
				buckets.append(amount)
				positive = positive or amount > 0
				offset += 4
			if positive:
				lots[id] = buckets
		rows.append({"slot":slot,"lots":lots})
	var state: Dictionary = Checkpoint.combine(decoded["state"],rows)
	if state.is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
