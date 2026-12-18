extends RefCounted
## Table and camera preferences (user://camera_settings.cfg). The settings screen
## writes them from the main menu as well as during a match; the HUD reads them
## at the start of a match and applies changes made in the match at once.

const PATH := "user://camera_settings.cfg"
## key -> [section, name, default]
const ENTRIES := {
	"park": ["board", "park", false],
	"traffic": ["board", "traffic", true],
	"rotation": ["camera", "rotation", 1.0],
	"pan": ["camera", "pan", 1.0],
	"dynamic": ["camera", "dynamic", false],
	"map": ["board", "map", "manhattan"],
}


static func load_all(path: String = PATH) -> Dictionary:
	var config := ConfigFile.new()
	config.load(path)
	var result := {}
	for key: String in ENTRIES:
		var entry: Array = ENTRIES[key]
		var value: Variant = config.get_value(entry[0], entry[1], entry[2])
		if entry[2] is bool:
			result[key] = bool(value)
		elif entry[2] is String:
			result[key] = str(value)
		else:
			result[key] = clampf(float(value), 0.25, 3.0)
	return result


static func store(key: String, value: Variant, path: String = PATH) -> void:
	if not ENTRIES.has(key):
		return
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(ENTRIES[key][0], ENTRIES[key][1], value)
	if config.save(path) != OK:
		push_warning("Einstellung konnte nicht gespeichert werden.")
