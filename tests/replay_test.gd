extends SceneTree
## Replay regression test: plays deterministic bot games and compares one digest per game
## with tests/replay_expected.txt. A digest covers the full log, every bot choice, every
## presentation cue (paced games) and the final state, so any change to rules, log text,
## cue order or setup shows up here.
##
## Check:   godot --headless --path . --script res://tests/replay_test.gd
## Record:  godot --headless --path . --script res://tests/replay_test.gd -- --record
## Record only after an intended change of rules, texts or cues, and say so in the commit.

const Bot := preload("res://tests/bot.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const EXPECTED := "res://tests/replay_expected.txt"
const SEEDS := 30
const MAX_STEPS := 4000
## Releases after the original roster, in the order they were added. A release's games
## play after all earlier ones, with the heroes and locations available at that point,
## so adding a release leaves every earlier digest as it was.
const RELEASES := ["X-Men", "X-Men Gold Team", "X-Men Blue Team", "Deadpool", "The Horsemen of Apocalypse", "X-Men First Class", "X-Force", "Phoenix Five", "Days of Future Past", "Fantastic Four", "X-Men Promos", "Spider-Geddon", "Multiverse"]
const LocationPool := preload("res://scripts/core/location_pool.gd")
## Games of earlier releases were recorded before this set's locations existed; effects
## that offer every location in the database (e.g. the Pyramid exchange) must not see them.
const LOCATIONS_HIDDEN_FROM := "X-Men First Class"
const CAMPAIGN_FINAL := {"opponents": ["black_dwarf", "ebony_maw", "proxima_midnight"],
	"stones": ["stone_mind", "stone_power", "stone_reality", "stone_space", "stone_soul"],
	"unlocked": [1, 2, 3, 4, 7]}

var _events: PackedStringArray = []


func _init() -> void:
	var lines := _play_all()
	if OS.get_cmdline_user_args().has("--record"):
		var file := FileAccess.open(EXPECTED, FileAccess.WRITE)
		file.store_string("\n".join(lines) + "\n")
		file.close()
		print("REPLAY_RECORDED · %d games" % lines.size())
		quit(0)
		return
	var expected := FileAccess.get_file_as_string(EXPECTED).strip_edges().split("\n")
	var mismatches := 0
	for i in maxi(lines.size(), expected.size()):
		var got := lines[i] if i < lines.size() else "<missing>"
		var want := expected[i] if i < expected.size() else "<missing>"
		if got != want:
			mismatches += 1
			if mismatches <= 10:
				printerr("Replay differs: expected '%s', got '%s'" % [want, got])
	if mismatches > 0:
		printerr("REPLAY_TEST_FAILED · %d of %d games differ" % [mismatches, expected.size()])
		quit(1)
		return
	print("REPLAY_TEST_OK · %d games identical" % lines.size())
	quit(0)


func _play_all() -> PackedStringArray:
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var villains: Array = db.villains.keys()
	villains.sort()
	# Keep seeds, teams and replay digests of the existing roster stable.
	var additions := villains.filter(func(id): return db.villains[id].get("expansion") == "Return of the Sinister Six")
	villains = villains.filter(func(id): return id not in additions) + additions
	# New seasons follow the original roster, preserving every legacy seed.
	var later := villains.filter(func(id): return db.villains[id].get("season", "Season 1") != "Season 1")
	villains = villains.filter(func(id): return id not in later) + later
	# Season 2 (X-Men) came after Season 3's Scarlet Witch: its villains play last, with the
	# whole roster and every location. All earlier games keep the heroes and locations
	# they had, so their digests stay comparable.
	var season_two := villains.filter(func(id): return _release(db.villains[id]) > 0)
	villains = villains.filter(func(id): return id not in season_two)
	for r in range(1, RELEASES.size() + 1):
		villains += season_two.filter(func(id): return _release(db.villains[id]) == r)
	var rosters: Array = []
	var pools: Array = []
	for r in RELEASES.size() + 1:
		rosters.append(heroes.filter(func(id): return _release(db.heroes[id]) <= r))
		pools.append(LocationPool.enabled_ids(db, []).filter(func(id): return _release(db.locations[id]) <= r))
	var buckets: Array = []
	for r in RELEASES.size():
		buckets.append(PackedStringArray())
	var lines: PackedStringArray = []
	var hero_cursor := 0
	for villain_index in villains.size():
		var villain_id: String = villains[villain_index]
		var release := _release(db.villains[villain_id])
		var roster: Array = rosters[release]
		# A replacement hero is picked by index after a score-mode K.O.
		# Preserve the roster which was available for that release.
		var complete_roster := db.heroes
		var all_locations := _hide_later_locations(db, release)
		# Magik also recruits from every available hero, including in the Gauntlet.
		if db.villains[villain_id].get("mode") == "score" or release >= RELEASES.find("Phoenix Five") + 1:
			db.heroes = complete_roster.duplicate()
			for id in complete_roster:
				if _release(complete_roster[id]) > release:
					db.heroes.erase(id)
		for s in SEEDS:
			var team: Array = []
			for i in 2 + s % 3:
				team.append(roster[(hero_cursor + i * 7) % roster.size()])
			hero_cursor += 1
			for paced in [false, true]:
				db.scenario = original.duplicate(true)
				db.scenario.villain = villain_id
				db.scenario.heroes = team
				if release < RELEASES.size():
					db.scenario.location_pool = pools[release].duplicate()
				var label := "%s/%d/%s" % [villain_id, s, "paced" if paced else "rules"]
				(buckets[release - 1] if release > 0 else lines).append(_play(db, 1000 + s * 31 + villain_index, paced, label))
		db.heroes = complete_roster
		db.locations = all_locations
	# Gauntlet campaign: a first match against every candidate, then the finale.
	var campaign: Array = []
	for villain_id in Campaign.candidates(db, {}):
		if villain_id not in additions and villain_id not in later:
			campaign.append([{}, villain_id])
	campaign.append([CAMPAIGN_FINAL, "thanos"])
	for villain_id in Campaign.candidates(db, {}):
		if villain_id in additions:
			campaign.append([{}, villain_id])
	for villain_id in Campaign.candidates(db, {}):
		if villain_id in later and villain_id not in season_two:
			campaign.append([{}, villain_id])
	for r in range(1, RELEASES.size() + 1):
		for villain_id in Campaign.candidates(db, {}):
			if villain_id in season_two and _release(db.villains[villain_id]) == r:
				campaign.append([{}, villain_id])
	for k in campaign.size():
		var entry: Array = campaign[k]
		var release := _release(db.villains[entry[1]])
		var roster: Array = rosters[release]
		# Thanos recruits from the full database. His existing fixtures were
		# recorded with all sets up through X-Men Blue Team.
		var all_heroes := db.heroes
		var all_locations := _hide_later_locations(db, release)
		if entry[1] == Campaign.FINAL_OPPONENT or release >= RELEASES.find("Phoenix Five") + 1:
			var roster_limit := RELEASES.find("X-Men Blue Team") + 1 if entry[1] == Campaign.FINAL_OPPONENT else release
			db.heroes = all_heroes.duplicate()
			for id in all_heroes:
				if _release(all_heroes[id]) > roster_limit:
					db.heroes.erase(id)
		for s in 3:
			db.scenario = original.duplicate(true)
			var team: Array = [roster[(k * 5) % roster.size()], roster[(k * 5 + 11) % roster.size()],
				roster[(k * 5 + 23) % roster.size()]]
			db.scenario.heroes = team.slice(0, 2 + s % 2)
			var label := "gauntlet/%s/%d" % [entry[1], s]
			if not Campaign.configure(db, entry[0], entry[1]):
				(buckets[release - 1] if release > 0 else lines).append(label + " not configurable")
				continue
			(buckets[release - 1] if release > 0 else lines).append(_play(db, 7000 + k * 13 + s, s == 1, label))
		db.heroes = all_heroes
		db.locations = all_locations
	for r in range(1, RELEASES.size() + 1):
		if not villains.any(func(id: String) -> bool: return _release(db.villains[id]) == r):
			buckets[r - 1].append_array(_heroes_only(db, original, villains, rosters[r], pools[r], r))
	for bucket: PackedStringArray in buckets:
		lines.append_array(bucket)
	return lines


## A set without a villain of its own: its heroes, two at a time with one of the others, against
## every villain of the earlier releases.
func _heroes_only(db: ContentDB, original: Dictionary, villains: Array, roster: Array, pool: Array, release: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var fresh := roster.filter(func(id: String) -> bool: return _release(db.heroes[id]) == release)
	var known := roster.filter(func(id: String) -> bool: return id not in fresh)
	var all_heroes := db.heroes
	var all_locations := _hide_later_locations(db, release)
	db.heroes = {}
	for id: String in all_heroes:
		if _release(all_heroes[id]) <= release:
			db.heroes[id] = all_heroes[id]
	for i in villains.size():
		if _release(db.villains[villains[i]]) > release:
			continue
		db.scenario = original.duplicate(true)
		db.scenario.villain = villains[i]
		db.scenario.heroes = [fresh[i % fresh.size()], fresh[(i + 1) % fresh.size()], known[(i * 7) % known.size()]]
		db.scenario.location_pool = pool.duplicate()
		lines.append(_play(db, 9000 + i * 31, i % 2 == 1, "%s/%s" % [RELEASES[release - 1], villains[i]]))
	db.heroes = all_heroes
	db.locations = all_locations
	return lines


## Hides the locations of sets newer than `release` (from LOCATIONS_HIDDEN_FROM on) from
## that game; returns the complete dictionary to restore afterwards.
func _hide_later_locations(db: ContentDB, release: int) -> Dictionary:
	var complete := db.locations
	var newest := maxi(release, RELEASES.find(LOCATIONS_HIDDEN_FROM))
	if newest >= RELEASES.size():
		return complete
	db.locations = {}
	for id: String in complete:
		if _release(complete[id]) <= newest:
			db.locations[id] = complete[id]
	return complete


## 0 for the original roster, else the 1-based position of the entry's set in RELEASES.
func _release(entry: Dictionary) -> int:
	return RELEASES.find(str(entry.get("expansion", ""))) + 1


func _play(db: ContentDB, seed_value: int, paced: bool, label: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919
	var game := GameController.new()
	_events.clear()
	if paced:
		game.paced = true
		game.presentation.connect(func(event: Dictionary) -> void: _events.append(_serialize(event)))
	game.setup(db, seed_value)
	var steps := 0
	var trail: PackedStringArray = []
	while not game.game_over and steps < MAX_STEPS:
		steps += 1
		if game.waiting:
			game.resume_presentation()
			continue
		if not game.pending.is_empty():
			var pick := rng.randi_range(0, game.pending["options"].size() - 1)
			trail.append("c%d" % pick)
			game.resolve_choice(pick)
			continue
		var actions := game.get_actions()
		if actions.is_empty():
			trail.append("no actions")
			break
		var action := Bot.choose(game, actions, rng)
		trail.append(_serialize(action))
		game.perform(action)
	var state: Array = [game.game_over, game.won, game.game_over_reason, game.storyline.size(),
		game.villain.health, game.missions_completed, game.rescued_total, game.defeated_total]
	for hero in game.heroes:
		state.append([hero.id, hero.location, hero.hand.size(), hero.ko])
	for loc in game.locations:
		state.append([loc.id, loc.tokens, loc.has_active_threat()])
	var blob := "\n".join(game.log_lines) + "|" + "\n".join(trail) + "|" + "\n".join(_events) + "|" + _serialize(state)
	return "%s %s steps=%d won=%s" % [label, blob.md5_text().left(16), steps, game.won]


func _serialize(value: Variant) -> String:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var parts: PackedStringArray = []
		for key in keys:
			parts.append(str(key) + ":" + _serialize(value[key]))
		return "{" + ",".join(parts) + "}"
	if value is Array:
		var parts: PackedStringArray = []
		for item in value:
			parts.append(_serialize(item))
		return "[" + ",".join(parts) + "]"
	if value is Callable:
		return "<callable %s>" % value.get_method()
	if value is Object:
		var object: Object = value
		return "<%s:%s:%s:%s>" % [object.get_class(), object.get("id"), object.get("index"), object.get("name")]
	return str(value)
