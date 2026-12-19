extends RefCounted
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/agriculture_codec.gd")
const PreviousStore = preload("res://shelter/power_store.gd")
const DIRECTORY: String = PreviousStore.DIRECTORY
var _store = Store.new(DIRECTORY,Codec)

func save(state: Dictionary) -> Dictionary:
	return _store.save(state)

func load_latest() -> Dictionary:
	return _store.load_latest()
