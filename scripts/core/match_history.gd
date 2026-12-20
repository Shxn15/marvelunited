class_name MatchHistory
extends RefCounted
const PATH := "user://match_history_v1.dat"
## Matches that keep their replay (move journal); older rows keep only their numbers,
## so the file stays small however many matches are played.
const REPLAYS := 50

static func load_history() -> Array:
	var f := FileAccess.open(PATH,FileAccess.READ)
	if f == null:
		return []
	var data = f.get_var(false)
	return data if data is Array else []

## Identifies one match: the same seed, team and villain is recorded once.
static func match_id(game: GameController) -> String:
	return str(game.initial_seed) + ":" + str(game.scenario.heroes) + ":" + game.villain.id

## The history row of a finished match.
static func row(game: GameController, won: bool) -> Dictionary:
	var heroes: Array = game.heroes.map(func(h): return h.id)
	var locations: Array = game.locations.map(func(loc): return loc.id)
	return {"id":match_id(game),"date":Time.get_datetime_string_from_system(),"heroes":heroes,"villain":game.villain.id,"locations":locations,"won":won,"seconds":int(game.elapsed_ms()/1000.0),"thugs":game.defeated_total,"rescued":game.rescued_total,
		# Since the statistics screen (MatchStats): older rows lack these fields.
		"scored":not game.score.is_empty(),"points":game.points(),
		"missions":game.missions_completed,"reason":game.game_over_reason,"team":heroes.size(),
		"villain_hp":game.villain.health,"villain_max":game.villain.max_health,
		# Everything the replay viewer needs to play the match again, and a fingerprint
		# of the log to notice when a later version plays it differently.
		"replay":{} if game.journal_stale else {"seed":game.initial_seed,"scenario":replay_scenario(game),
			"journal":game.journal.duplicate(true),"log_md5":log_md5(game.log_lines)}}

## The scenario as setup used it: an empty location pool meant every enabled location,
## which a restored save would read as the original eight.
static func replay_scenario(game: GameController) -> Dictionary:
	var scenario := game.scenario.duplicate(true)
	if scenario.get("location_pool", []).is_empty():
		scenario["location_pool"] = preload("res://scripts/core/location_pool.gd").enabled_ids(game.db, [])
	return scenario

static func log_md5(lines: Array) -> String:
	return "\n".join(lines).md5_text()


## Whether `replay` still plays to the recorded match with today's rules and data.
## Rows from before the fingerprint cannot be checked and count as playable.
static func replay_matches(db: ContentDB, replay: Dictionary) -> bool:
	if not replay.has("log_md5"):
		return true
	var scenario := db.scenario
	db.scenario = (replay.get("scenario", {}) as Dictionary).duplicate(true)
	var game := GameController.new()
	game.setup(db, int(replay.get("seed", 0)))
	for entry: Dictionary in replay.get("journal", []):
		if entry.has("action"):
			game.perform(entry.action)
		elif entry.has("choice"):
			game.resolve_choice(int(entry.choice))
	db.scenario = scenario
	var same := log_md5(game.log_lines) == str(replay.log_md5)
	game.abandon()
	return same


## Drops the replay of every row but the newest REPLAYS (in place).
static func trim_replays(history: Array) -> void:
	for i in maxi(0, history.size() - REPLAYS):
		if history[i] is Dictionary:
			history[i].erase("replay")


static func record(game: GameController, won: bool) -> void:
	var history := load_history()
	var id := match_id(game)
	if history.any(func(r): return r.id == id):
		return
	history.append(row(game, won))
	trim_replays(history)
	var f := FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if f == null:
		push_warning("Statistik konnte nicht gespeichert werden.")
		return
	f.store_var(history,false)
	f.close()
	if DirAccess.rename_absolute(PATH+".tmp",PATH) != OK:
		push_warning("Statistik konnte nicht gespeichert werden.")

static func actor_name(db: Dictionary, id: String) -> String:
	return str(db.get(id,{}).get("name",id))

static func duration(seconds: int) -> String:
	return "%d h %02d min" % [int(seconds/3600.0),int(seconds/60.0)%60]

static func summary(rows: Array) -> String:
	var t := MatchStats.totals(MatchStats.normalize(rows))
	return "%d Partien · %d Siege · %d Niederlagen · %.0f %% Siegquote" % [t.matches,t.wins,t.losses,t.rate]
