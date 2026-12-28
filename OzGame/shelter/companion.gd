extends RefCounted
## C02: one voluntary ground-floor escort. Membership and escort are independent.
const Registry = preload("res://outbreak/civilian_registry.gd")
const Terrain = preload("res://world/terrain.gd")
const RANGE := 96
enum Mode { FREE, FOLLOW, WAIT, RETURN }
const LABEL := ["livre","seguindo","aguardando","voltando à base"]
var worker := 0
var mode := Mode.FREE
var destination := 0
var used := false
var contact := 0
var notice := ""
var status := ""
var _path: Array[Vector2i] = []
var _front: Array[Vector2i] = []
var _parents := {}
var _index := 0
var _goal := Vector2i.ZERO
var _revision := -1

func in_reach(actors: RefCounted, id: int) -> bool:
	var player: Dictionary = actors.actor_view(actors.player_id())
	var actor: Dictionary = actors.actor_view(id)
	return id != actors.player_id() and not actor.is_empty() and actor["state"] in [Registry.State.ROUTINE,Registry.State.FLEE] and player["floor"] == 0 and actor["floor"] == 0 and actors.can_sense(player["pixel"],0,actor["pixel"],0,RANGE)

func nearby(actors: RefCounted) -> Array[int]:
	var result: Array[int] = []
	var player: Dictionary = actors.actor_view(actors.player_id())
	if player["floor"] != 0:
		return result
	var best := RANGE*RANGE+1
	var nearest := 0
	for id in actors.active_ids():
		if id == actors.player_id():
			continue
		var a: Dictionary = actors.actor_view(id)
		if a["floor"] != 0 or a["state"] not in [Registry.State.ROUTINE,Registry.State.FLEE]:
			continue
		var pixel: Vector2i = a["pixel"]
		var distance := pixel.distance_squared_to(player["pixel"])
		if distance <= RANGE*RANGE and actors.can_sense(player["pixel"],0,pixel,0,RANGE):
			result.append(id)
			if distance < best:
				nearest = id
				best = distance
	if nearest != 0:
		result.erase(nearest)
		result.push_front(nearest)
	return result

func open(actors: RefCounted, cycle: bool) -> bool:
	var ids := nearby(actors)
	if ids.is_empty():
		contact = 0
		notice = "Aproxime-se de um civil visível no térreo."
		return false
	if cycle:
		ids.sort()
		contact = ids[(ids.find(contact)+1)%ids.size()]
	else:
		contact = worker if worker in ids else ids[0]
	notice = "Civil #%d selecionado." % contact
	return true

func _reset_route() -> void:
	_path.clear()
	_front.clear()
	_parents.clear()
	_index = 0
	_revision = -1

func set_order(id: int, next: Mode, base: int = 0) -> void:
	worker = id
	mode = next
	destination = base
	used = true
	status = LABEL[mode]
	_reset_route()

func _refuse(reason: String) -> bool:
	notice = reason
	return false

func command(key: int, actors: RefCounted, bases: RefCounted, farm: RefCounted) -> bool:
	if contact == 0 or contact not in nearby(actors):
		return _refuse("Fora de alcance. Aproxime-se ou use Tab.")
	var actor: Dictionary = actors.actor_view(contact)
	var board: RefCounted = farm.planting_orders() if farm.has_community_board() else null
	var home: int = board.member_base(contact) if board != null else 0
	if home != 0 and bases.is_independent(home):
		return _refuse("Tenho compromisso com minha comunidade.")
	if key == KEY_5 and worker == contact:
		set_order(0,Mode.FREE)
		notice = "Acompanhamento encerrado. Vínculo com a base preservado."
		return true
	if actor["state"] != Registry.State.ROUTINE:
		return _refuse("Estou fugindo. Fale comigo quando for seguro.")
	if board != null and board.busy(contact):
		return _refuse("Tenho uma tarefa. Aguarde ou cancele no F6.")
	if key == KEY_1:
		if worker != 0:
			return _refuse("Já estamos juntos." if worker == contact else "Dispense o acompanhante atual primeiro.")
		# Temporary stable disposition, local trust and need for shelter.
		var cautious := contact%4 == 0
		if actor["health"] < 30:
			return _refuse("Estou ferido demais para acompanhar você.")
		if cautious and home == 0 and bases.active_id() == 0 and actor["health"] >= 60:
			return _refuse("Ainda não confio em você. Tem algum abrigo?")
		farm.planting_orders()
		set_order(contact,Mode.FOLLOW)
		notice = "Aceito. Vou seguir você."
		return true
	if worker != contact:
		return _refuse("Convide este civil primeiro com 1.")
	match key:
		KEY_2:
			set_order(worker,Mode.FOLLOW)
			notice = "Vou seguir você."
		KEY_3:
			set_order(worker,Mode.WAIT)
			notice = "Vou aguardar aqui."
		KEY_4:
			var base: int = home if home != 0 else bases.active_id()
			if not bases.base_view(base).get("claimed",false):
				return _refuse("Não há uma base disponível.")
			set_order(worker,Mode.RETURN,base)
			notice = "Indo para a base #%d." % base
		_:
			return _refuse("Comando indisponível.")
	return true

func advance(actors: RefCounted, bases: RefCounted, farm: RefCounted, site: RefCounted, offset := Vector2i.ZERO) -> void:
	if worker == 0:
		return
	var a: Dictionary = actors.actor_view(worker)
	if a.is_empty() or a["state"] in [Registry.State.DEAD,Registry.State.TRANSFORMED]:
		set_order(0,Mode.FREE)
		contact = 0
		notice = "Acompanhante perdido."
		return
	if mode == Mode.RETURN and not bases.base_view(destination).get("claimed",false):
		set_order(worker,Mode.WAIT)
		notice = "Base abandonada. Aguardando."
	if a["state"] == Registry.State.FLEE or farm.planting_orders().busy(worker):
		status = "em fuga" if a["state"] == Registry.State.FLEE else "em tarefa"
		_reset_route()
		return
	status = LABEL[mode]
	if mode == Mode.WAIT:
		return
	var player: Dictionary = actors.actor_view(actors.player_id())
	if worker not in actors.active_ids() or (mode == Mode.FOLLOW and player["floor"] != 0):
		status = "aguardando no térreo"
		return
	var pos: Vector2i = a["pixel"]
	var goal: Vector2i = player["pixel"]
	if mode == Mode.RETURN:
		if bases.worker_inside(destination,worker):
			set_order(worker,Mode.WAIT)
			notice = "Cheguei à base."
			return
		var bounds: Rect2i = bases.base_view(destination)["bounds"]
		goal = bounds.position*Terrain.TILE_SIZE + bounds.size*16
	else:
		goal += offset
		var reach := 36 if offset == Vector2i.ZERO else 6
		if pos.distance_squared_to(goal) <= reach*reach and actors.can_sense(pos,0,goal,0,reach):
			_reset_route()
			return
	_move(actors,site,pos,goal)

# Cardinal steps through the same collision checks as all civilians. Use a
# bounded local detour when direct progress stops. No teleport on failure.
func _move(actors: RefCounted, site: RefCounted, pos: Vector2i, goal: Vector2i) -> void:
	if _revision != site.geometry_revision() or _goal.distance_squared_to(goal) > 64*64:
		_reset_route()
	if _front.is_empty() and _path.is_empty():
		var d := goal-pos
		var x := Vector2i(clampi(d.x,-4,4),0)
		var y := Vector2i(0,clampi(d.y,-4,4))
		for delta in ([x,y] if absi(d.x) >= absi(d.y) else [y,x]):
			if delta != Vector2i.ZERO and actors.move_step(worker,delta):
				return
		_goal = goal
		_revision = site.geometry_revision()
		_front.append(pos)
		_parents[pos] = pos
	if _path.is_empty():
		status = "buscando caminho"
		for i in range(16):
			if _index >= _front.size() or _index >= 4096:
				status = "rota bloqueada"
				return
			var point := _front[_index]
			_index += 1
			if point.distance_squared_to(_goal) < pos.distance_squared_to(_goal) and (point.distance_squared_to(_goal) > 256*256 or site.can_sense(point,0,_goal,0,256)):
				while point != pos:
					_path.append(point)
					point = _parents[point]
				_front.clear()
				_parents.clear()
				break
			for dir: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
				var step := dir*8
				if not _parents.has(point+step) and site.can_step(point,step,0):
					_parents[point+step] = point
					_front.append(point+step)
	if not _path.is_empty():
		var next: Vector2i = _path.pop_back()
		if not actors.move_step(worker,next-pos) or _path.is_empty():
			_reset_route()
