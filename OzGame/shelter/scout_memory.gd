extends RefCounted
## Individual bounded memory of actual traversals, visible supplies and sensed
## hazards. No entries for undiscovered containers or unseen threats.
const Terrain = preload("res://world/terrain.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Containers = preload("res://survival/container_registry.gd")
const Route = preload("res://shelter/ration_route.gd")
const Clock = preload("res://core/world_clock.gd")
const VISIT := 0
const DANGER := 1
const SOURCE := 2
const GOAL := 3
const CAPS := [64,16,Containers.MAX_CONTAINERS,1]
const MAX_ROWS := (Registry.MAX_ENTITIES-1)*(64+16+Containers.MAX_CONTAINERS+1)
const DANGER_TICKS := 1800
const SOURCE_TICKS := 7200
# Reports are distinct from first-hand observations. A report cannot become
# a visit, an expedition goal or an original witness for further transmission.
const MAX_REPORT_ROWS := (Registry.MAX_ENTITIES-1)*(16+Containers.MAX_CONTAINERS)
const REPORT_LIMIT := 4
var _workers: Dictionary={}
var _reports: Dictionary={}

func _key(kind: int,pixel: Vector2i,value: int) -> int:
	if kind==SOURCE:
		return value
	if kind==GOAL:
		return 0
	# 128x128 tile world, use non-negative stable index.
	var cell:=Route.cell(pixel)
	var origin:=Terrain.MIN_CHUNK*Terrain.CHUNK_TILES
	var side:= (Terrain.MAX_CHUNK-Terrain.MIN_CHUNK+1)*Terrain.CHUNK_TILES
	return (cell.y-origin)*side+cell.x-origin

func _put(worker: int,kind: int,pixel: Vector2i,value: int,mask: int,tick: int) -> void:
	var kinds: Dictionary=_workers.get(worker,{})
	var rows: Dictionary=kinds.get(kind,{})
	var key:=_key(kind,pixel,value)
	if not rows.has(key) and rows.size()>=CAPS[kind]:
		var oldest: int=-1
		for id in rows.keys():
			if oldest<0 or rows[id]["tick"]<rows[oldest]["tick"] or (rows[id]["tick"]==rows[oldest]["tick"] and id<oldest):
				oldest=id
		rows.erase(oldest)
	rows[key]={"worker":worker,"kind":kind,"pixel":pixel,"value":value,"mask":mask,"tick":tick}
	kinds[kind]=rows
	_workers[worker]=kinds

func visit(worker: int,pixel: Vector2i,tick: int) -> void:
	_put(worker,VISIT,pixel,0,0,tick)

func danger(worker: int,pixel: Vector2i,tick: int) -> void:
	_put(worker,DANGER,pixel,0,0,tick)
	_discard_superseded(worker,DANGER,_key(DANGER,pixel,0),tick)

func source(worker: int,pixel: Vector2i,id: int,mask: int,tick: int) -> void:
	_put(worker,SOURCE,pixel,id,mask,tick)
	_discard_superseded(worker,SOURCE,id,tick)

func goal(worker: int,pixel: Vector2i,base: int,tick: int) -> void:
	_put(worker,GOAL,pixel,base,0,tick)

func _rows(worker: int,kind: int) -> Dictionary:
	return _workers.get(worker,{}).get(kind,{})

func has_visits(worker: int) -> bool:
	return not _rows(worker,VISIT).is_empty()

func last_visit(worker: int,pixel: Vector2i) -> int:
	var rows := _rows(worker,VISIT)
	var newest: int=-1
	# Tiny memories are cheaper to scan. A full memory has up to 64
	# visited cells; the 32px radius intersects at most 3x3 32px cells.
	# The existing checkpoint key is already a spatial index, so no
	# new state, ordering, or restore obligations are introduced.
	if rows.size()<=9:
		for row in rows.values():
			if pixel.distance_squared_to(row["pixel"])<=32*32:
				newest=maxi(newest,row["tick"])
		return newest
	var low := Route.cell(pixel-Vector2i(32,32))
	var high := Route.cell(pixel+Vector2i(32,32))
	var origin := Terrain.MIN_CHUNK*Terrain.CHUNK_TILES
	var side := (Terrain.MAX_CHUNK-Terrain.MIN_CHUNK+1)*Terrain.CHUNK_TILES
	for y in range(low.y,high.y+1):
		var offset := (y-origin)*side-origin
		for x in range(low.x,high.x+1):
			var key := offset+x
			if not rows.has(key):
				continue
			var row: Dictionary=rows[key]
			if pixel.distance_squared_to(row["pixel"])<=32*32:
				newest=maxi(newest,row["tick"])
	return newest

func risky(worker: int,pixel: Vector2i,now: int) -> bool:
	var direct:=_rows(worker,DANGER)
	var reports:=_report_rows(worker,DANGER)
	for key in direct:
		var row: Dictionary=direct[key]
		if reports.has(key) and reports[key]["tick"]>row["tick"]:
			continue
		if now-row["tick"]<=DANGER_TICKS and pixel.distance_squared_to(row["pixel"])<=48*48:
			return true
	for key in reports:
		var row: Dictionary=reports[key]
		if direct.has(key) and direct[key]["tick"]>=row["tick"]:
			continue
		if now-row["tick"]<=DANGER_TICKS and pixel.distance_squared_to(row["pixel"])<=48*48:
			return true
	return false

func planned(worker: int) -> Dictionary:
	return _rows(worker,GOAL).get(0,{}).duplicate()

func remembered(worker: int,now: int) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var effective:=_rows(worker,SOURCE).duplicate()
	for key in _report_rows(worker,SOURCE):
		var row: Dictionary=_report_rows(worker,SOURCE)[key]
		if not effective.has(key) or effective[key]["tick"]<row["tick"]:
			effective[key]=row
	for row in effective.values():
		if row["mask"]!=0 and now-row["tick"]<=SOURCE_TICKS:
			result.append(row.duplicate())
	result.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		return a["value"]<b["value"])
	return result

func summary(worker: int,now: int) -> Dictionary:
	var hazards:=0
	for row in _rows(worker,DANGER).values():
		if now-row["tick"]<=DANGER_TICKS:
			hazards+=1
	return {"visited":_rows(worker,VISIT).size(),"sources":_rows(worker,SOURCE).size(),"danger":hazards}

func checkpoint() -> Array:
	var result: Array=[]
	var ids:=_workers.keys()
	ids.sort()
	for worker in ids:
		for kind in range(CAPS.size()):
			var rows:=_rows(worker,kind)
			var keys:=rows.keys()
			keys.sort()
			for key in keys:
				result.append(rows[key].duplicate())
	return result

func clear() -> void:
	_workers.clear()
	_reports.clear()

func restore(rows: Array,actors: RefCounted,supplies: RefCounted,bases: RefCounted,now: int) -> bool:
	if rows.size()>MAX_ROWS:
		return false
	var staged := new_memory()
	var prior_worker:=1
	var prior_kind:=-1
	var prior_key:=-1
	var count:=0
	for row in rows:
		if typeof(row)!=TYPE_DICTIONARY or row.size()!=6 or typeof(row.get("worker"))!=TYPE_INT or typeof(row.get("kind"))!=TYPE_INT or typeof(row.get("pixel"))!=TYPE_VECTOR2I or typeof(row.get("value"))!=TYPE_INT or typeof(row.get("mask"))!=TYPE_INT or typeof(row.get("tick"))!=TYPE_INT:
			return false
		var worker: int=row["worker"]
		var kind: int=row["kind"]
		var pixel: Vector2i=row["pixel"]
		var value: int=row["value"]
		var mask: int=row["mask"]
		if worker<=1 or actors.actor_view(worker).is_empty() or kind<0 or kind>=CAPS.size() or pixel.x<Terrain.MIN_PIXEL or pixel.y<Terrain.MIN_PIXEL or pixel.x>=Terrain.MAX_PIXEL or pixel.y>=Terrain.MAX_PIXEL or row["tick"]<0 or row["tick"]>now:
			return false
		if kind==SOURCE:
			if mask<0 or mask>=(1<<Containers.COMMUNITY_ITEMS.size()) or not supplies.npc_supply_position_matches(value,pixel):
				return false
		elif kind==GOAL:
			if mask!=0 or bases.base_view(value).is_empty():
				return false
		elif value!=0 or mask!=0:
			return false
		var key:=_key(kind,pixel,value)
		if worker<prior_worker or (worker==prior_worker and (kind<prior_kind or (kind==prior_kind and key<=prior_key))):
			return false
		count=1 if worker!=prior_worker or kind!=prior_kind else count+1
		if count>CAPS[kind]:
			return false
		staged._put(worker,kind,pixel,value,mask,row["tick"])
		prior_worker=worker
		prior_kind=kind
		prior_key=key
	_workers=staged._workers
	_reports.clear()
	return true

func new_memory() -> RefCounted:
	return get_script().new()

# R7d — individual second-hand observations with eyewitness provenance.
func _report_rows(worker: int,kind: int) -> Dictionary:
	return _reports.get(worker,{}).get(kind,{})

func _discard_superseded(worker: int,kind: int,key: int,tick: int) -> void:
	var rows:=_report_rows(worker,kind)
	if rows.has(key) and rows[key]["tick"]<=tick:
		rows.erase(key)

func _put_report(row: Dictionary) -> void:
	var worker: int=row["worker"]
	var kind: int=row["kind"]
	var key:=_key(kind,row["pixel"],row["value"])
	var kinds: Dictionary=_reports.get(worker,{})
	var rows: Dictionary=kinds.get(kind,{})
	if not rows.has(key) and rows.size()>=CAPS[kind]:
		var oldest: int=-1
		for id in rows:
			if oldest<0 or rows[id]["tick"]<rows[oldest]["tick"] or (rows[id]["tick"]==rows[oldest]["tick"] and id<oldest):
				oldest=id
		# Never evict a fresher report in favor of a stale one.
		if row["tick"]<rows[oldest]["tick"] or (row["tick"]==rows[oldest]["tick"] and key<oldest):
			return
		rows.erase(oldest)
	rows[key]=row.duplicate()
	kinds[kind]=rows
	_reports[worker]=kinds

# The maintenance domain authorizes physical contact. Only the sender's
# original visits to sources/danger are eligible; observation time never resets.
func transmit(sender: int,recipient: int,now: int) -> int:
	if sender<=1 or recipient<=1 or sender==recipient:
		return 0
	var candidates: Array[Dictionary]=[]
	for kind in [DANGER,SOURCE]:
		var ttl:=DANGER_TICKS if kind==DANGER else SOURCE_TICKS
		var seen:=_rows(recipient,kind)
		var reported:=_report_rows(recipient,kind)
		for key in _rows(sender,kind):
			var row: Dictionary=_rows(sender,kind)[key]
			if row["tick"]>now or now-row["tick"]>ttl or (seen.has(key) and seen[key]["tick"]>=row["tick"]) or (reported.has(key) and reported[key]["tick"]>=row["tick"]):
				continue
			candidates.append(row)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		if a["kind"]!=b["kind"]:
			return a["kind"]<b["kind"] # danger first
		if a["tick"]!=b["tick"]:
			return a["tick"]>b["tick"]
		return _key(a["kind"],a["pixel"],a["value"])<_key(b["kind"],b["pixel"],b["value"]))
	var transferred:=0
	for observed in candidates:
		if transferred>=REPORT_LIMIT:
			break
		var row:=observed.duplicate()
		row["worker"]=recipient
		row["sender"]=sender
		row["received"]=now
		_put_report(row)
		var stored: Dictionary=_report_rows(recipient,row["kind"]).get(_key(row["kind"],row["pixel"],row["value"]),{})
		if stored==row:
			transferred+=1
	return transferred

func report_summary(worker: int,now: int) -> Dictionary:
	var count: Dictionary={"sources":0,"danger":0}
	for kind in [DANGER,SOURCE]:
		var ttl:=DANGER_TICKS if kind==DANGER else SOURCE_TICKS
		for row in _report_rows(worker,kind).values():
			if now-row["tick"]<=ttl:
				count["danger" if kind==DANGER else "sources"]+=1
	return count

func report_checkpoint() -> Array:
	var result: Array=[]
	var workers:=_reports.keys()
	workers.sort()
	for worker in workers:
		for kind in [DANGER,SOURCE]:
			var rows:=_report_rows(worker,kind)
			var keys:=rows.keys()
			keys.sort()
			for key in keys:
				result.append(rows[key].duplicate())
	return result

func restore_reports(rows: Array,actors: RefCounted,supplies: RefCounted,now: int) -> bool:
	if rows.size()>MAX_REPORT_ROWS:
		return false
	var staged:=new_memory()
	var prior_worker:=1
	var prior_kind:=-1
	var prior_key:=-1
	var count:=0
	for row in rows:
		if typeof(row)!=TYPE_DICTIONARY or row.size()!=8 or typeof(row.get("worker"))!=TYPE_INT or typeof(row.get("sender"))!=TYPE_INT or typeof(row.get("kind"))!=TYPE_INT or typeof(row.get("pixel"))!=TYPE_VECTOR2I or typeof(row.get("value"))!=TYPE_INT or typeof(row.get("mask"))!=TYPE_INT or typeof(row.get("tick"))!=TYPE_INT or typeof(row.get("received"))!=TYPE_INT:
			return false
		var worker: int=row["worker"]
		var sender: int=row["sender"]
		var kind: int=row["kind"]
		var pixel: Vector2i=row["pixel"]
		var value: int=row["value"]
		var mask: int=row["mask"]
		if worker<=1 or sender<=1 or worker==sender or actors.actor_view(worker).is_empty() or actors.actor_view(sender).is_empty() or kind not in [DANGER,SOURCE] or pixel.x<Terrain.MIN_PIXEL or pixel.y<Terrain.MIN_PIXEL or pixel.x>=Terrain.MAX_PIXEL or pixel.y>=Terrain.MAX_PIXEL:
			return false
		if row["tick"]<0 or row["received"]<row["tick"] or row["received"]>now or row["received"]-row["tick"]>(DANGER_TICKS if kind==DANGER else SOURCE_TICKS):
			return false
		if kind==SOURCE:
			if mask<0 or mask>=(1<<Containers.COMMUNITY_ITEMS.size()) or not supplies.npc_supply_position_matches(value,pixel):
				return false
		elif value!=0 or mask!=0:
			return false
		var key:=_key(kind,pixel,value)
		var direct:=_rows(worker,kind)
		if direct.has(key) and direct[key]["tick"]>=row["tick"]:
			return false
		if worker<prior_worker or (worker==prior_worker and (kind<prior_kind or (kind==prior_kind and key<=prior_key))):
			return false
		count=1 if worker!=prior_worker or kind!=prior_kind else count+1
		if count>CAPS[kind]:
			return false
		staged._put_report(row)
		prior_worker=worker
		prior_kind=kind
		prior_key=key
	_reports=staged._reports
	return true
