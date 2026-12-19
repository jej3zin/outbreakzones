extends RefCounted
## Dedicated profile; never point the Shelter codec at existing Survival saves.
const Store = preload("res://outbreak/checkpoint_store.gd")
const Codec = preload("res://shelter/play_codec.gd")
const DIRECTORY: String = "user://shelter-play/v1"
var _store = Store.new(DIRECTORY,Codec)

func save(state: Dictionary) -> Dictionary:
	return _store.save(state)

func load_latest() -> Dictionary:
	return _store.load_latest()
