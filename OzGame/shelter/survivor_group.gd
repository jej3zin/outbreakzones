extends RefCounted
## One player leader. Each companion keeps its own decision and navigation state.
const Civil = preload("res://shelter/companion.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const LIMIT := 4
const VOICE := 224
const VULNERABLE := 50
var members := {}
var used := false
var expanded := false
var panel := false
var notice := ""
var replies := {}
var rally := {}
const RALLY_MODE := 4
var _talk := Civil.new()
var contact: int:
	get: return _talk.contact
	set(value): _talk.contact = value
var worker: int:
	get: return members.keys()[0] if not members.is_empty() else 0
var mode: int:
	get: return members[worker].mode if worker else Civil.Mode.FREE
var destination: int:
	get: return members[worker].destination if worker else 0
var status: String:
	get: return members[worker].status if worker else ""
var _last_player := Vector2i.ZERO
var _heading := Vector2i.DOWN
var _started := false

func in_reach(actors: RefCounted,id: int) -> bool:
	return _talk.in_reach(actors,id)

func open(actors: RefCounted,cycle: bool) -> bool:
	panel = false
	_talk.worker = worker if members.size() == 1 else 0
	var ok := _talk.open(actors,cycle)
	notice = _talk.notice
	return ok

func add(civil: RefCounted) -> void:
	used = true
	if civil.worker != 0:
		members[civil.worker] = civil
		expanded = expanded or members.size() > 1

func command(key: int,actors: RefCounted,bases: RefCounted,farm: RefCounted) -> bool:
	var id := contact
	if key == KEY_1 and not members.has(id) and members.size() >= LIMIT:
		notice = "Grupo cheio. O limite é de quatro acompanhantes."
		return false
	var civil: RefCounted = members[id] if members.has(id) else Civil.new()
	civil.contact = id
	var ok: bool = civil.command(key,actors,bases,farm)
	notice = civil.notice
	if ok:
		rally.erase(id)
		if key == KEY_5:
			members.erase(id)
		else:
			add(civil)
		replies.erase(id)
	return ok

func can_hear(actors: RefCounted,id: int) -> bool:
	var leader: Dictionary = actors.actor_view(actors.player_id())
	var other: Dictionary = actors.actor_view(id)
	return not other.is_empty() and leader["floor"] == 0 and other["floor"] == 0 and actors.can_sense(leader["pixel"],0,other["pixel"],0,VOICE)

func collective(key: int,actors: RefCounted,bases: RefCounted,farm: RefCounted) -> bool:
	if key not in [KEY_2,KEY_3,KEY_4,KEY_6] or not panel:
		return false
	replies.clear()
	var accepted := 0
	for id in members:
		var civil: RefCounted = members[id]
		var actor: Dictionary = actors.actor_view(id)
		if not can_hear(actors,id):
			replies[id] = "fora de alcance"
		elif actor["state"] != Registry.State.ROUTINE:
			replies[id] = "em perigo"
		elif farm.planting_orders().busy(id):
			replies[id] = "tarefa ativa"
		else:
			var base: int = farm.planting_orders().member_base(id)
			if base == 0:
				base = bases.active_id()
			if key == KEY_4 and not bases.base_view(base).get("claimed",false):
				replies[id] = "sem base"
				continue
			rally.erase(id)
			match key:
				KEY_2: civil.set_order(id,Civil.Mode.FOLLOW)
				KEY_6:
					expanded = true
					rally[id] = true
					civil.set_order(id,Civil.Mode.FOLLOW)
				KEY_3: civil.set_order(id,Civil.Mode.WAIT)
				KEY_4: civil.set_order(id,Civil.Mode.RETURN,base)
			replies[id] = "OK"
			accepted += 1
	notice = "Ordem recebida por %d de %d." % [accepted,members.size()] if members.size() else "Use E para convidar um civil."
	return accepted > 0

func _formation(actors: RefCounted,farm: RefCounted) -> Array[int]:
	var close: Array[int] = []
	var flank: Array[int] = []
	for id in members:
		if members[id].mode != Civil.Mode.FOLLOW or farm.planting_orders().busy(id):
			continue
		var actor: Dictionary = actors.actor_view(id)
		if actor.get("state") != Registry.State.ROUTINE:
			continue
		if actor["health"] <= VULNERABLE:
			close.append(id)
		else:
			flank.append(id)
	close.append_array(flank)
	return close

func advance(actors: RefCounted,bases: RefCounted,farm: RefCounted,site: RefCounted,medical: Dictionary = {}) -> void:
	if members.is_empty():
		return
	var pos: Vector2i = actors.actor_view(actors.player_id())["pixel"]
	if _started and pos != _last_player:
		var d := pos-_last_player
		_heading = Vector2i(signi(d.x),0) if absi(d.x) > absi(d.y) else Vector2i(0,signi(d.y))
	_last_player = pos
	_started = true
	var line := _formation(actors,farm)
	var right := Vector2i(_heading.y,-_heading.x)
	var slots := [-_heading*28,-_heading*44+right*32,-_heading*44-right*32,-_heading*66]
	var gathered := 0
	for id in members.keys():
		var civil: RefCounted = members[id]
		if medical.has(id):
			civil.status = "tratando"
			continue
		var index := line.find(id)
		var offset := Vector2i.ZERO
		if index >= 0 and line.size() > 1:
			offset = slots[index]
			if not site.can_sense(pos,0,pos+offset,0,96):
				# Collapse to single file if the flank would cross a wall.
				offset = -_heading*(20+index*18)
				if not site.can_sense(pos,0,pos+offset,0,96):
					offset = Vector2i.ZERO
		civil.advance(actors,bases,farm,site,offset)
		if rally.has(id) and civil.worker != 0 and index >= 0 and can_hear(actors,id):
			var pixel: Vector2i = actors.actor_view(id)["pixel"]
			if pixel.distance_squared_to(pos+offset) <= (36*36 if offset == Vector2i.ZERO else 36):
				gathered += 1
				civil.status = "reunido"
			elif civil.status == Civil.LABEL[Civil.Mode.FOLLOW]:
				civil.status = "reagrupando"
		if civil.worker == 0:
			members.erase(id)
			rally.erase(id)
			replies.erase(id)
			if contact == id:
				contact = 0
			notice = "Civil #%d deixou o grupo." % id

	if not rally.is_empty() and gathered == rally.size():
		for id in rally:
			members[id].set_order(id,Civil.Mode.WAIT)
		rally.clear()
		notice = "Reagrupamento concluído. Use 2 para seguir."

# Read-only shared projection for both the native panel and F1 diagnostic.
func presentation_view(actors: RefCounted, defenses: Dictionary = {}, simulation: RefCounted = null) -> Dictionary:
	var rows: Array[Dictionary] = []
	for id in members:
		var a: Dictionary = actors.actor_view(id)
		if a.is_empty():
			continue
		var label: String = "defendendo" if defenses.has(id) and a.get("state") == Registry.State.FLEE else members[id].status
		var separated := not can_hear(actors,id)
		if separated:
			label = "separado • " + label
		var care := "proteger" if a["health"] <= VULNERABLE else ""
		var bleeding := 0
		if simulation != null:
			var wound: Dictionary = simulation.npc_injury_view(id)
			bleeding = int(wound.get("bleeding",0))
			if simulation.npc_medical_actions().has(id):
				label = "tratando"
		rows.append({"id":id,"health":a["health"],"care":care,"bleeding":bleeding,"status":label,"separated":separated,"reply":replies.get(id,"")})
	return {"mode":"group","members":rows,"limit":LIMIT,"notice":notice}

func summary(actors: RefCounted, defenses: Dictionary = {}, simulation: RefCounted = null) -> String:
	var view := presentation_view(actors,defenses,simulation)
	var lines := PackedStringArray(["GRUPO   %d/%d     Líder • você     F2 fechar" % [members.size(),LIMIT],
		"2 Seguir   3 Aguardar   4 Voltar à base   6 Reagrupar"])
	for row in view.members:
		var care := " • "+str(row.care) if not str(row.care).is_empty() else ""
		if row.bleeding>0:
			care += " S%d"%row.bleeding
		lines.append("#%d   Vida %d%s   |   %s   |   %s" % [row.id,row.health,care,row.status,row.reply])
	lines.append(notice)
	return "\n".join(lines)
