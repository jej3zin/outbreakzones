extends RefCounted
## Same immutable profile, new reader; use only when scene is upgraded to schema 6.
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/base_codec.gd")
const PreviousStore = preload("res://shelter/play_store.gd")
const DIRECTORY: String = PreviousStore.DIRECTORY
var _store = Store.new(DIRECTORY,Codec)

func save(state: Dictionary) -> Dictionary:
	return _store.save(state)

func load_latest() -> Dictionary:
	return _store.load_latest()
