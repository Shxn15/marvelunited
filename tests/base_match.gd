extends RefCounted
## Seed 16 in the original UI tests depends on these eight locations and
## their order. Keep the fixtures independent of the installed expansions.
const LOCATIONS := ["shield_hq","stark_labs","central_park","avengers_mansion",
	"times_square","avengers_tower","helicarrier","nypd"]


static func prepare(root: Window) -> void:
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_location_pool = LOCATIONS.duplicate()
	session.restart_ids = ["iron_man","black_widow"]
	session.restart_villain = "ultron"


static func select(menu: Node) -> void:
	menu._excluded_locations = menu._db.locations.keys().filter(func(id): return id not in LOCATIONS)



## The whole location pool of the original release (no Season 2 sets), in load order.
static func original_pool() -> Array:
	var db := ContentDB.new()
	db.load_all()
	return preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id: String) -> bool: return not db.locations[id].has("season"))


## Starts the default match on that pool, so a scene test keeps its table when sets
## are added.
static func prepare_original_pool(root: Window) -> void:
	prepare(root)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_location_pool = original_pool()


## Every location but those of Multiverse, for fixed seeds from before that set.
static func pool_before_multiverse(db: ContentDB) -> Array:
	return preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id: String) -> bool: return db.locations[id].get("expansion") != "Multiverse")
