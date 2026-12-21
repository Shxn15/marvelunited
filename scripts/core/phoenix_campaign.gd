class_name PhoenixCampaign
extends RefCounted
## The Phoenix Five campaign between matches: which villains are left, which heroes
## are not available yet, the progress file, and the scenario of the next match. The
## rules inside a match are in phoenix_villain.gd. A match of the campaign carries
## scenario.phoenix = {"defeated": [ids, first defeated first], "team": [hero ids]}.

const DATA := "res://data/phoenix_five.json"
const SAVE := "user://phoenix_five_campaign.cfg"


## The five villains in the order of the box.
static func villains(db: ContentDB) -> Array:
	return db._load_json(DATA).villains


## The six Phoenix Force threat cards (data as in a villain file).
static func force_cards(db: ContentDB) -> Array:
	return db._load_json(DATA).threats


static func defeated(state: Dictionary) -> Array:
	return state.get("defeated", [])


## Villains still to be fought.
static func candidates(db: ContentDB, state: Dictionary) -> Array:
	return villains(db).filter(func(id: String) -> bool: return not defeated(state).has(id))


## Heroes that cannot be played yet: their Phoenix Five version is still undefeated.
static func banned(db: ContentDB, state: Dictionary) -> Array:
	var result := []
	for id: String in candidates(db, state):
		result.append_array(db.villains[id].get("hero_ids", []))
	return result


static func allowed(db: ContentDB, state: Dictionary, team: Array) -> bool:
	var blocked := banned(db, state)
	return not team.any(func(id: String) -> bool: return blocked.has(id))


## Prepares db.scenario for the next match; false when the choice breaks the rules.
static func configure(db: ContentDB, state: Dictionary, opponent: String, team: Array, pool: Array) -> bool:
	if not candidates(db, state).has(opponent) or not allowed(db, state, team):
		return false
	db.scenario["phoenix"] = {"defeated": defeated(state).duplicate(), "team": team.duplicate()}
	db.scenario.erase("gauntlet")
	db.scenario.villain = opponent
	db.scenario["location_pool"] = pool.duplicate()
	db.scenario["training"] = false
	return true


static func active(g: GameState) -> bool:
	return g.scenario.has("phoenix")


## Number of this battle, 1 to 5.
static func battle(g: GameState) -> int:
	return defeated(g.scenario.get("phoenix", {})).size() + 1


## The progress after a finished match. Empty when the campaign is over: any defeat
## ends it, and so does the win over the last villain.
static func checkpoint(g: GameState) -> Dictionary:
	if not active(g) or not g.game_over or not g.won:
		return {}
	var done: Array = defeated(g.scenario.phoenix) + [g.villain.id]
	if done.size() >= villains(g.db).size():
		return {}
	return {"defeated": done, "team": g.scenario.heroes.duplicate()}


static func save_point(state: Dictionary, path := SAVE) -> bool:
	var file := ConfigFile.new()
	file.set_value("phoenix", "progress", state)
	if file.save(path + ".tmp") != OK:
		return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func load_point(path := SAVE) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return {}
	var state: Variant = file.get_value("phoenix", "progress", {})
	if not state is Dictionary or not state.get("defeated") is Array or not state.get("team") is Array:
		return {}
	if state.defeated.size() < 1 or state.defeated.size() > 4:
		return {}
	return state
