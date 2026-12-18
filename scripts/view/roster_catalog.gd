class_name RosterCatalog
extends RefCounted
## UI-only metadata; explicit JSON metadata overrides thematic defaults.
const TEAMS := {
	"ant_man":["Avengers"],"black_widow":["Avengers"],"captain_america":["Avengers"],"captain_marvel":["Avengers"],"hulk":["Avengers"],"iron_man":["Avengers"],"wasp":["Avengers"],"thor":["Avengers","Asgard"],"black_panther":["Avengers","Wakanda"],"shuri":["Wakanda"],"beta_ray_bill":["Asgard"],"valkyrie":["Asgard"],"korg":["Asgard"],"gamora":["Guardians of the Galaxy"],"groot":["Guardians of the Galaxy"],"rocket":["Guardians of the Galaxy"],"star_lord":["Guardians of the Galaxy"],"spider_man":["Spider-Verse","Avengers"],"ghost_spider":["Spider-Verse"],"miles_morales":["Spider-Verse"],"spider_ham":["Spider-Verse"],"winter_soldier":["Avengers"]
}
const CORE := ["ant_man","black_widow","captain_america","captain_marvel","hulk","iron_man","wasp","ultron","red_skull","taskmaster"]
const ALIASES := {"iron_man":["Tony Stark"],"captain_america":["Steve Rogers"],"black_widow":["Natasha Romanoff"],"hulk":["Bruce Banner"],"captain_marvel":["Carol Danvers"],"ant_man":["Scott Lang"],"wasp":["Janet van Dyne"],"spider_man":["Peter Parker"],"ghost_spider":["Gwen Stacy","Spider Gwen"],"miles_morales":["Spider Man"],"star_lord":["Peter Quill"],"winter_soldier":["Bucky Barnes"],"rocket":["Rocket Raccoon"]}
var favorites: Dictionary = {}
var settings_path := "user://roster_favorites.cfg"

func load_favorites() -> void:
	favorites.clear()
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		var stored = cfg.get_value("roster","favorites",[])
		if stored is Array:
			for id in stored:
				favorites[str(id)] = true

func is_favorite(kind: String,id: String) -> bool:
	return favorites.has(kind+":"+id)

func toggle_favorite(kind: String,id: String) -> void:
	var key := kind+":"+id
	if favorites.has(key):
		favorites.erase(key)
	else:
		favorites[key] = true
	var cfg := ConfigFile.new()
	cfg.set_value("roster","favorites",favorites.keys())
	if cfg.save(settings_path) != OK:
		push_warning("Favoriten konnten nicht gespeichert werden.")

static func teams(actor: Dictionary) -> Array:
	var value = actor.get("teams",TEAMS.get(str(actor.get("id","")),[]))
	return value if value is Array and not value.is_empty() else ["Nicht zugeordnet"]

static func expansion(actor: Dictionary) -> String:
	return str(actor.get("expansion","Grundspiel" if str(actor.get("id","")) in CORE else "Nicht zugeordnet"))

## Release season for the gallery; every character so far belongs to Season 1.
## A character JSON may name another one with "season".
static func season(actor: Dictionary) -> String:
	return str(actor.get("season","Season 1"))

static func normalize(value: String) -> String:
	return value.to_lower().replace("-","").replace("_","").replace(" ","").replace("'","").replace("’","")

func matches(kind: String,actor: Dictionary,query: String,team: String,pack: String,only_favorites: bool) -> bool:
	var id := str(actor.get("id",""))
	if kind == "villain" and actor.get("campaign_only", false):
		return false
	if only_favorites and not is_favorite(kind,id):
		return false
	if not team.is_empty() and not team in teams(actor):
		return false
	if not pack.is_empty() and expansion(actor) != pack:
		return false
	var fields: Array = [id,str(actor.get("name",id))]
	fields.append_array(ALIASES.get(id,[]))
	var extra = actor.get("aliases",[])
	if extra is Array:
		fields.append_array(extra)
	var needle := normalize(query.strip_edges())
	if needle.is_empty():
		return true
	for item in fields:
		if normalize(str(item)).contains(needle):
			return true
	return false

func sorted_ids(actors: Dictionary,kind: String,query: String,team: String,pack: String,only_favorites: bool,order: int) -> Array:
	var ids: Array = []
	for id in actors:
		if matches(kind,actors[id],query,team,pack,only_favorites):
			ids.append(id)
	ids.sort_custom(func(a,b):
		if order == 2 and is_favorite(kind,a) != is_favorite(kind,b):
			return is_favorite(kind,a)
		var left := str(actors[a].get("name",a)).to_lower()
		var right := str(actors[b].get("name",b)).to_lower()
		if left == right:
			return str(a) < str(b)
		return left > right if order == 1 else left < right)
	return ids
