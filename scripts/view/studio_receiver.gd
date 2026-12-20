extends Node
## Opt-in Godot debugger channel, no listener, no persistence, no game-state access.
static var studio_profile := preload("res://design/studio.tres")
var defaults := {}
var limits := {}


func _ready() -> void:
	if OS.has_feature("editor") and EngineDebugger.is_active():
		EngineDebugger.register_message_capture("mu_studio", _capture)
		EngineDebugger.send_message("mu_studio:ready", [])


func _exit_tree() -> void:
	if EngineDebugger.has_capture("mu_studio"):
		EngineDebugger.unregister_message_capture("mu_studio")


func _capture(message: String, data: Array) -> bool:
	if message != "preview" or data.size() != 1 or not data[0] is Dictionary:
		return false
	if defaults.is_empty():
		for property in studio_profile.get_property_list():
			if property.type == TYPE_FLOAT and property.hint == PROPERTY_HINT_RANGE:
				var spec := str(property.hint_string).split(",")
				var key := str(property.name)
				limits[key] = Vector2(float(spec[0]), float(spec[1]))
				defaults[key] = studio_profile.get(key)
	for key: String in defaults:
		var value: Variant = data[0].get(key, defaults[key])
		if (value is float or value is int) and is_finite(value):
			studio_profile.set(key, clampf(value, limits[key].x, limits[key].y))
	studio_profile.emit_changed()
	return true
