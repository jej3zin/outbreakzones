extends RefCounted
## Session-only remapping. Persistence and settings UI are future work.
const ACTIONS = [&"move_left", &"move_right", &"move_up", &"move_down", &"move_sprint", &"move_crouch"]

static func rebind(action: StringName, keycode: Key) -> bool:
	if not ACTIONS.has(action) or not InputMap.has_action(action) or keycode == 0:
		return false
	for other in ACTIONS:
		if other == action:
			continue
		for existing in InputMap.action_get_events(other):
			if existing is InputEventKey and existing.physical_keycode == keycode:
				return false
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	Input.action_release(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	return true
