class_name OnlineProfile
extends RefCounted
## What this computer remembers for online matches: the name of its player, the hero chosen last,
## and the place it had last, so that a game that was closed finds the way back.

## Scripted runs (tests, screenshot tool) leave the file of the player alone.
static var path := "user://online_profile%s.cfg" % ("_test" if OS.get_cmdline_args().has("--script") else "")


static func player_name() -> String:
	return str(_load().get_value("profile", "name", ""))


static func hero() -> String:
	return str(_load().get_value("profile", "hero", ""))


## {"code", "pass"} of the lobby this player was in as a guest; an empty code for none.
static func last_place() -> Dictionary:
	var config := _load()
	var known: Variant = config.get_value("place", "pass", PackedByteArray())
	return {"code": str(config.get_value("place", "code", "")), "pass": known if known is PackedByteArray else PackedByteArray()}


static func remember_name(who: String) -> void:
	_store("profile", {"name": who.strip_edges()})


static func remember_hero(id: String) -> void:
	_store("profile", {"hero": id})


static func remember_place(code: String, old_pass: PackedByteArray) -> void:
	_store("place", {"code": code, "pass": old_pass})


static func _load() -> ConfigFile:
	var config := ConfigFile.new()
	config.load(path)
	return config


## A second window of this computer (SecondWindow) shares the file, but it is not this player.
static func _store(section: String, values: Dictionary) -> void:
	if SecondWindow.is_this():
		return
	var config := _load()
	for key: String in values:
		config.set_value(section, key, values[key])
	config.save(path)
