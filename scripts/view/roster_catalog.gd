class_name RosterCatalog
extends RefCounted
## UI-only metadata of the roster: favorites, filters and search. Teams, set,
## season and search names come from the character JSON.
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

## Teams, set and search names come from the character JSON ("teams", "expansion", "aliases").
static func teams(actor: Dictionary) -> Array:
	var value = actor.get("teams",[])
	return value if value is Array and not value.is_empty() else ["Nicht zugeordnet"]

static func expansion(actor: Dictionary) -> String:
	return str(actor.get("expansion","Nicht zugeordnet"))

## Release season for the gallery. Legacy data defaults to Season 1.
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


## Everybody a filter leaves, in its order. Opponents who only appear in a campaign are missing, unless
## they are fought together as one (Sinister Six) or `campaigns` asks for them.
func filtered(actors: Dictionary, kind: String, by: RosterFilter, campaigns := false) -> Array:
	var ids := actors.keys().filter(func(id: String) -> bool:
		var actor: Dictionary = actors[id]
		if actor.get("campaign_only", false) and not campaigns and not actor.has("members"):
			return false
		if not by.season.is_empty() and season(actor) != by.season or by.favorites and not is_favorite(kind, id):
			return false
		return matches("", actor, by.query, by.team, by.pack, false))
	ids.sort_custom(func(a: String, b: String) -> bool:
		if by.order == 2 and is_favorite(kind, a) != is_favorite(kind, b):
			return is_favorite(kind, a)
		var left := str(actors[a].get("name", a)).to_lower()
		var right := str(actors[b].get("name", b)).to_lower()
		if left == right:
			return a < b
		return left > right if by.order == 1 else left < right)
	return ids


## The seasons these actors come from, in order.
static func seasons(actors: Array) -> Array:
	var all := []
	for actor: Dictionary in actors:
		if season(actor) not in all:
			all.append(season(actor))
	all.sort()
	return all


## Short names of teams and sets, for buttons.
const SHORT := {"Guardians of the Galaxy": "GUARDIANS", "Return of the Sinister Six": "SINISTER SIX", "The Infinity Gauntlet": "GAUNTLET",
	"Enter the Spider-Verse": "SPIDER-VERSE", "Guardians of the Galaxy Remix": "GUARDIANS", "The Horsemen of Apocalypse": "APOCALYPSE"}


static func short(tag: String) -> String:
	return SHORT.get(tag, tag.to_upper())


## The teams (or with `sets` the sets) of these actors, the largest first; those of the same size by name.
static func largest(actors: Array, sets := false) -> Array:
	var counts := {}
	for actor: Dictionary in actors:
		for tag: String in ([expansion(actor)] if sets else teams(actor)):
			if tag != "Nicht zugeordnet":
				counts[tag] = int(counts.get(tag, 0)) + 1
	var tags := counts.keys()
	tags.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b] if counts[a] != counts[b] else a < b)
	return tags


## What an opponent has to lose against so many heroes.
static func health_text(actor: Dictionary, team_size: int) -> String:
	if actor.get("mode") == "prelude":
		return "4 REITER  /  JE %d PLÄNE" % (2 if team_size == 2 else 3)
	if actor.get("mode") == "survival":
		return "ÜBERLEBEN  /  %d HELDEN" % team_size
	if actor.has("members"):
		return "%d GEGNER  /  JE %d LP" % [actor.members.size(), team_size]
	if actor.get("missions_win", false):
		return "SIEG DURCH 3 MISSIONEN"
	if actor.get("invulnerable", false):
		return "%d MASTERPLÄNE" % (8 + team_size)
	return "%d LP  /  %d HELDEN" % [actor.health[str(team_size)], team_size]
