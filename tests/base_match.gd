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
