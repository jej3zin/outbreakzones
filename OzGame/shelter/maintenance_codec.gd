extends RefCounted
## Fixed-width bounded schema 7. Explicit item order is part of the disk format.
const Previous = preload("res://shelter/base_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Checkpoint = preload("res://shelter/maintenance_checkpoint.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Maintenance = preload("res://shelter/base_maintenance.gd")
const Inventory = preload("res://survival/inventory.gd")
const MAGIC: int = Previous.MAGIC
const SCHEMA: int = 7
const DIGEST_SIZE: int = 32
const HEADER_SIZE: int = 28
const ITEMS: Array[String] = ["water","food","cloth","bandage","wood","stone","scrap"]
const ROW_SIZE: int = 32
const MAX_BYTES: int = HEADER_SIZE+Previous.MAX_BYTES+Bases.MAX_BASES*ROW_SIZE+DIGEST_SIZE

static func encode(state: Dictionary, generation: int) -> PackedByteArray:
	if generation < 1 or generation > Legacy.MAX_GENERATION or typeof(state.get("schema")) != TYPE_INT or state["schema"] != SCHEMA or Checkpoint.restore(state).is_empty():
		return PackedByteArray()
	var payload: PackedByteArray = Previous.encode(state["bases"],generation)
	if payload.is_empty():
		return PackedByteArray()
	var maintenance: Dictionary = state["maintenance"]
	var rows: Array = maintenance["stocks"]
	var body := PackedByteArray()
	body.resize(HEADER_SIZE)
	body.encode_s32(0,MAGIC)
	body.encode_s32(4,SCHEMA)
	body.encode_s32(8,generation)
	body.encode_s32(12,Maintenance.SCHEMA)
	body.encode_s32(16,payload.size())
	body.encode_s32(20,rows.size())
	body.encode_s32(24,maintenance["day"])
	body.append_array(payload)
	var extra := PackedByteArray()
	extra.resize(rows.size()*ROW_SIZE)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var counts: Dictionary = row["inventory"]["counts"]
		# Reject a new catalog item until a deliberate disk format upgrade.
		for item in counts:
			if item not in ITEMS:
				return PackedByteArray()
		var offset: int = i*ROW_SIZE
		extra.encode_s32(offset,row["id"])
		for j in range(ITEMS.size()):
			extra.encode_s32(offset+4+j*4,int(counts.get(ITEMS[j],0)))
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
	if schema in [5,Previous.SCHEMA]:
		return Previous.decode(record,generation)
	if schema != SCHEMA:
		return {"status":"incompatible"}
	if body.size() < HEADER_SIZE:
		return {"status":"corrupt"}
	if body.decode_s32(12) != Maintenance.SCHEMA:
		return {"status":"incompatible"}
	var length: int = body.decode_s32(16)
	var count: int = body.decode_s32(20)
	if length < Previous.HEADER_SIZE+DIGEST_SIZE or length > Previous.MAX_BYTES or count < 0 or count > Bases.MAX_BASES or body.size() != HEADER_SIZE+length+count*ROW_SIZE:
		return {"status":"corrupt"}
	var decoded: Dictionary = Previous.decode(body.slice(HEADER_SIZE,HEADER_SIZE+length),generation)
	if decoded.get("status") != "ok":
		return {"status":"incompatible" if decoded.get("status") == "incompatible" else "corrupt"}
	if decoded["state"].get("schema") != Previous.SCHEMA:
		return {"status":"corrupt"}
	var rows: Array = []
	for i in range(count):
		var offset: int = HEADER_SIZE+length+i*ROW_SIZE
		var counts: Dictionary = {}
		for j in range(ITEMS.size()):
			var amount: int = body.decode_s32(offset+4+j*4)
			if amount < 0:
				return {"status":"corrupt"}
			if amount > 0:
				counts[ITEMS[j]] = amount
		rows.append({"id":body.decode_s32(offset),"inventory":{"schema":Inventory.SCHEMA,"mass_limit_g":Maintenance.STOCK_MASS,"volume_limit_ml":Maintenance.STOCK_VOLUME,"counts":counts}})
	var state := {"schema":SCHEMA,"bases":decoded["state"],"maintenance":{"schema":Maintenance.SCHEMA,"day":body.decode_s32(24),"stocks":rows}}
	if Checkpoint.restore(state).is_empty():
		return {"status":"corrupt"}
	return {"status":"ok","generation":generation,"state":state}
