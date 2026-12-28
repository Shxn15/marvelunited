extends SceneTree
## Final checks of the two campaign modes with the test bot:
## - complete Infinity Gauntlet campaigns (three battles, then Thanos) with every
##   team size: opponents, stones and power-ups carry over through checkpoints and
##   the save file, the stones only grow, the finale ends the campaign;
## - Sinister Six matches with every team size: they end, defeated members stay
##   defeated, a saved journal replays to the same log.

const Campaign := preload("res://scripts/core/gauntlet.gd")
const Bot := preload("res://tests/bot.gd")
const TEAMS := [["iron_man", "captain_america"], ["thor", "hulk", "black_widow"], ["spider_man", "wasp", "ant_man", "captain_marvel"]]
const SAVE := "user://modes_campaign_test.cfg"

var db := ContentDB.new()
var original: Dictionary
var rng := RandomNumberGenerator.new()


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	rng.seed = 2026
	var stats := {"campaigns": 0, "finales": 0, "thanos_won": 0, "snapped": 0, "battles": 0}
	for c in 9:
		_campaign(TEAMS[c % 3], 500 + c * 31, stats)
	# The finale from a prepared campaign state, with every team size.
	var finale := {"opponents": ["black_dwarf", "ebony_maw", "proxima_midnight"], "stones": ["stone_mind", "stone_power", "stone_soul"], "unlocked": [1, 2, 3, 4], "team": []}
	for c in 6:
		var state := finale.duplicate(true)
		state.team = TEAMS[c % 3].duplicate()
		db.scenario = original.duplicate(true)
		assert(Campaign.configure(db, state, Campaign.FINAL_OPPONENT))
		db.scenario["heroes"] = state.team.duplicate()
		var g := GameController.new()
		g.setup(db, 700 + c)
		assert(g.gauntlet.finale and g.villain.id == Campaign.FINAL_OPPONENT and g.gauntlet.stones.size() == 3)
		_play(g)
		stats.finales += 1
		stats.thanos_won += 1 if g.won else 0
		assert(not g.gauntlet.can_continue())
		g.abandon()
	stats.campaigns += 6
	print("Gauntlet: %d Kampagnen, %d Kämpfe, %d Finale, %d Siege gegen Thanos, %d Mal alle Steine" % [stats.campaigns, stats.battles, stats.finales, stats.thanos_won, stats.snapped])
	assert(stats.finales + stats.snapped == stats.campaigns)
	var six := {"games": 0, "won": 0}
	for c in 12:
		_sinister_six(TEAMS[c % 3], 900 + c * 13, six)
	print("Sinister Six: %d Partien, %d Siege" % [six.games, six.won])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("MODES_CAMPAIGN_OK")
	quit()


func _play(g: GameController) -> void:
	for i in 6000:
		if g.game_over:
			return
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
		else:
			var actions := g.get_actions()
			assert(not actions.is_empty(), "Keine Aktionen gegen " + g.villain.id)
			g.perform(Bot.choose(g, actions, rng))
	assert(false, "Partie endet nicht: " + g.villain.id)


func _campaign(team: Array, seed_value: int, stats: Dictionary) -> void:
	stats.campaigns += 1
	var state := {}
	var stones_before := 0
	for battle in 4:
		var candidates := Campaign.candidates(db, state)
		assert(not candidates.is_empty())
		var final_game: bool = state.get("opponents", []).size() == 3
		assert(final_game == (candidates == [Campaign.FINAL_OPPONENT]))
		var opponent: String = candidates[(seed_value + battle) % candidates.size()]
		db.scenario = original.duplicate(true)
		assert(Campaign.configure(db, state, opponent))
		db.scenario["heroes"] = team.duplicate()
		var g := GameController.new()
		g.setup(db, seed_value + battle)
		var run := g.gauntlet
		assert(run.enabled and run.finale == final_game and g.villain.id == opponent)
		# Some opponents bring locations of their own.
		var own: Array = db.villains[opponent].get("opposite_locations", []) + [db.villains[opponent].get("starting_location", "")]
		assert(g.locations.all(func(l: LocationState) -> bool: return l.id in Campaign.locations(db, final_game) or l.id in own))
		# setup resolves the opening plan. An immediate defeat (e.g. all
		# locations in crisis) already awards the three stones in this deck.
		var expected: Array = state.get("stones", []).duplicate()
		assert(expected.size() == stones_before)
		if g.game_over and not g.won and not final_game:
			expected.append_array(run.deck_stones)
		assert(run.stones == expected)
		_play(g)
		stats.battles += 1
		assert(run.stones.size() >= stones_before and run.stones.size() <= 6)
		assert(run.unlocked.size() <= 2 * (battle + 1))
		if final_game:
			stats.finales += 1
			stats.thanos_won += 1 if g.won else 0
			assert(not run.can_continue() and run.checkpoint(g).is_empty())
			g.abandon()
			return
		if run.stones.size() >= 6:
			stats.snapped += 1
			assert(not g.won and not run.can_continue() and "sechs" in g.game_over_reason)
			g.abandon()
			return
		var point := run.checkpoint(g)
		assert(point.opponents.size() == battle + 1 and point.opponents.back() == opponent)
		assert(point.team == team)
		# The checkpoint survives the save file unchanged.
		assert(Campaign.save_point(point, SAVE))
		var loaded := Campaign.load_point(SAVE)
		assert(loaded == point, "Kampagnenstand nach dem Laden verändert")
		state = loaded
		stones_before = run.stones.size()
		g.abandon()
	assert(false, "Kampagne ohne Ende")


func _sinister_six(team: Array, seed_value: int, stats: Dictionary) -> void:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain": "sinister_six", "heroes": team.duplicate(), "training": false}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	assert(g.six != null and g.six.members.size() == 6)
	var defeated := {}
	for i in 6000:
		if g.game_over:
			break
		for id in g.six.members:
			var m: SixEncounter.Member = g.six.members[id]
			if defeated.has(id):
				assert(m.health <= 0, "%s kehrt zurück" % id)
			elif m.health <= 0:
				defeated[id] = true
		if not g.pending.is_empty():
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
		else:
			var actions := g.get_actions()
			assert(not actions.is_empty())
			g.perform(Bot.choose(g, actions, rng))
	assert(g.game_over, "Sinister Six endet nicht")
	stats.games += 1
	stats.won += 1 if g.won else 0
	if g.won:
		assert(g.six.members.values().all(func(m: SixEncounter.Member) -> bool: return m.health <= 0))
	# A saved match is its journal: replaying it gives the same match.
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain": "sinister_six", "heroes": team.duplicate(), "training": false}, true)
	var replay := GameController.new()
	replay.setup(db, seed_value)
	for step in g.journal:
		if step.has("choice"):
			replay.resolve_choice(step.choice)
		else:
			replay.perform(step.action)
	assert(replay.game_over and replay.won == g.won and replay.log_lines == g.log_lines, "Sinister-Six-Wiederholung weicht ab")
	g.abandon()
	replay.abandon()
