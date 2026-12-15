extends RefCounted
## Pure selection logic plus local preferences; the match stores an explicit
## eligible pool in its scenario so saved games and restarts are independent.

const SETTINGS_PATH := "user://location_pool.cfg"


static func required_count(db: ContentDB) -> int:
	return maxi(1, int(db.scenario.get("location_count", 6)))


static func enabled_ids(db: ContentDB, excluded: Array) -> Array:
	var result: Array = []
	for id in db.locations:
		if db.locations[id].get("expansion") != "Gauntlet Thanos" and not excluded.has(id):
			result.append(id)
	return result


static func set_enabled(db: ContentDB, excluded: Array, id: String, enabled: bool) -> bool:
	if not db.locations.has(id) or db.locations[id].get("expansion") == "Gauntlet Thanos":
		return false
	if enabled:
		if not excluded.has(id):
			return false
		excluded.erase(id)
		return true
	if excluded.has(id) or enabled_ids(db, excluded).size() <= required_count(db):
		return false
	excluded.append(id)
	return true


static func load_excluded(db: ContentDB, path: String = SETTINGS_PATH) -> Array:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return []
	var value: Variant = config.get_value("locations", "excluded", [])
	if not value is Array:
		return []
	var result: Array = []
	for id in value:
		if id is String and not result.has(id):
			result.append(id)
	# If content has been removed since the last run, recover a valid pool.
	if enabled_ids(db, result).size() < required_count(db):
		return []
	return result


static func save_excluded(excluded: Array, path: String = SETTINGS_PATH) -> bool:
	var config := ConfigFile.new()
	config.set_value("locations", "excluded", excluded)
	return config.save(path) == OK
