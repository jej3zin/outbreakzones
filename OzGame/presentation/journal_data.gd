extends RefCounted
## Optional survival guidance and bounded session-only records. No quest or save authority.
const Foods = preload("res://survival/food_catalog.gd")
const MAX_EVENTS := 40
const MAX_NOTES := 20
const MAX_NOTE_LENGTH := 180
const EVENTS := {
	"collect":"Recursos coletados.",
	"eat":"Alimento consumido.",
	"drink":"Água consumida.",
	"bandage":"Bandagem aplicada.",
	"sleep":"Descanso iniciado.",
	"wake":"Descanso encerrado.",
	"base":"Base criada ou selecionada.",
	"abandon":"Base abandonada.",
	"expand":"Território da base ampliado.",
	"build":"Estrutura construída.",
	"repair":"Estrutura reparada.",
	"reinforce":"Estrutura reforçada.",
	"plant":"Semente plantada.",
	"water_crop":"Cultivo irrigado.",
	"harvest":"Colheita transferida ao estoque.",
	"recruit":"Sobrevivente incorporado ao grupo.",
	"dismiss":"Sobrevivente dispensado do grupo.",
	"save":"Partida salva.",
	"load":"Partida carregada."
}
var _events: Array[Dictionary] = []
var _notes: Array[Dictionary] = []
var _next_id := 1

static func goals(status: Dictionary) -> Array[Dictionary]:
	var counts: Dictionary = status.get("counts",{})
	var food: int = 0
	for id in Foods.RELIEF:
		food += int(counts.get(id,0))
	var water: int = counts.get("water",0)
	var bandage: int = counts.get("bandage",0)
	var base: bool = status.get("base",false)
	var group: int = status.get("group",0)
	var regions: int = status.get("regions",0)
	return [
		{"title":"Reserva de alimentos","done":food>0,"detail":"%d porções na carga" % food,"hint":"G • coletar suprimentos"},
		{"title":"Reserva de água","done":water>0,"detail":"%d unidades na carga" % water,"hint":"G • coletar água"},
		{"title":"Primeiros socorros","done":bandage>0,"detail":"%d bandagens na carga" % bandage,"hint":"G • coletar bandagens"},
		{"title":"Estabelecer base","done":base,"detail":"Base ativa" if base else "Nenhuma base ativa","hint":"B • ocupar / criar base"},
		{"title":"Explorar a região","done":regions>=2,"detail":"%d regiões conhecidas" % regions,"hint":"F4 • consultar mapa"},
		{"title":"Encontrar companhia","done":group>0,"detail":"%d membros no grupo" % group,"hint":"E • conversar e convidar"}
	]

func record(code: String, stamp: String) -> bool:
	if not EVENTS.has(code):
		return false
	_events.append({"stamp":stamp,"text":EVENTS[code]})
	if _events.size() > MAX_EVENTS:
		_events.pop_front()
	return true

func add_note(text: String, stamp: String) -> bool:
	var clean := text.strip_edges()
	if clean.is_empty() or clean.length() > MAX_NOTE_LENGTH or _notes.size() >= MAX_NOTES:
		return false
	_notes.append({"id":_next_id,"stamp":stamp,"text":clean})
	_next_id += 1
	return true

func remove_note(id: int) -> bool:
	for i in _notes.size():
		if _notes[i].id == id:
			_notes.remove_at(i)
			return true
	return false

func notes() -> Array[Dictionary]:
	return _notes.duplicate(true)

func events() -> Array[Dictionary]:
	return _events.duplicate(true)

func reset() -> void:
	_events.clear()
	_notes.clear()
	_next_id = 1
