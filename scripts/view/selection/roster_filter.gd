class_name RosterFilter
extends RefCounted
## Which heroes or opponents the player wants to see: a name, one team, one set, one season, only
## favourites, and in which order (RosterCatalog.sorted_ids()).

const ORDERS := ["A–Z", "Z–A", "FAVORITEN ZUERST"]
var query := ""
var team := ""
var pack := ""
var season := ""
var favorites := false
var order := 0


func clear() -> void:
	query = ""
	team = ""
	pack = ""
	season = ""
	favorites = false
	order = 0


## Whether everybody is seen.
func open() -> bool:
	return query.strip_edges().is_empty() and team.is_empty() and pack.is_empty() and season.is_empty() and not favorites
