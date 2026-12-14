extends RefCounted
## Persistent visibility preferences; independent of selection widgets.

static func load_hidden(path: String) -> Array:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		var hidden = config.get_value("heroes", "hidden", [])
		if hidden is Array:
			return hidden
	return []


static func save_hidden(path: String, hidden: Array) -> bool:
	var config := ConfigFile.new()
	config.set_value("heroes", "hidden", hidden)
	return config.save(path) == OK
