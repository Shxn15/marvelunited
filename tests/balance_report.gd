extends SceneTree
## Balance report: plays every villain with the simple bot (tests/bot.gd) and the
## planning bot (scripts/core/bot_planner.gd) on the same seeds and teams and prints win
## rates, storyline length and the most common way of losing, per villain and mode.
## Not a test (no success marker); measurements go to docs/balance.md with the date.
##
##   godot --headless --path . --script res://tests/balance_report.gd -- [games] [mode] [villain ...]
##   games: per villain and bot (default 20); mode: normal (default), solo or gauntlet;
##   villains: ids to limit the run to (default all).

const Simple := preload("res://tests/bot.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const MAX_STEPS := 4000
const BOTS := ["simple", "planner"]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 20
	var mode := args[1] if args.size() > 1 else "normal"
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var villains: Array = args.slice(2) if args.size() > 2 else db.villains.keys()
	villains.sort()
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var started := Time.get_ticks_msec()
	print("Balance · %s · %d Partien je Schurke und Bot" % [mode, games])
	print("| Schurke | Einfach | Planer | Storyline E/P | häufigste Niederlage (Planer) |")
	print("|---|---|---|---|---|")
	var totals := {"simple": 0, "planner": 0}
	var played := 0
	for villain_id: String in villains:
		var result := {}
		for bot: String in BOTS:
			result[bot] = {"wins": 0, "story": 0, "losses": {}}
		var count := 0
		for g in games:
			var team: Array = []
			for i in 2 + g % 3:
				team.append(heroes[(g * 5 + i * 7) % heroes.size()])
			for bot: String in BOTS:
				db.scenario = original.duplicate(true)
				if not _configure(db, mode, villain_id, team):
					break
				var game := _play(db, 500 + g * 17, bot)
				var r: Dictionary = result[bot]
				r.story += game.storyline.size()
				if game.won:
					r.wins += 1
				else:
					var reason := game.game_over_reason if game.game_over else "kein Ende"
					for hero: HeroState in game.heroes:
						reason = reason.replace(hero.name, "Held")
					reason = reason.left(48)
					r.losses[reason] = int(r.losses.get(reason, 0)) + 1
				if bot == "planner":
					count += 1
		if count == 0:
			continue
		played += count
		for bot: String in BOTS:
			totals[bot] += result[bot].wins
		print("| %s | %d%% | %d%% | %.0f / %.0f | %s |" % [villain_id,
			100 * result.simple.wins / count, 100 * result.planner.wins / count,
			float(result.simple.story) / count, float(result.planner.story) / count,
			_top(result.planner.losses)])
	if played > 0:
		print("Gesamt: einfach %d%%, Planer %d%% · %d Partien je Bot · %.0f s" % [100 * totals.simple / played,
			100 * totals.planner / played, played, (Time.get_ticks_msec() - started) / 1000.0])
	quit(0)


static func _configure(db: ContentDB, mode: String, villain_id: String, team: Array) -> bool:
	db.scenario.heroes = team
	match mode:
		"solo":
			db.scenario.villain = villain_id
			db.scenario.heroes = team.slice(0, 3) if team.size() >= 3 else team + [team[0]]
			db.scenario["solo"] = true
		"gauntlet":
			return Campaign.configure(db, {}, villain_id)
		_:
			db.scenario.villain = villain_id
	return true


## Plays one match to the end with the named bot; choices go to the bot as well.
static func _play(db: ContentDB, seed_value: int, bot: String) -> GameController:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919
	var game := GameController.new()
	game.setup(db, seed_value)
	var steps := 0
	var planner := bot == "planner"
	# The last idle table, from which a question can be put again.
	var point: ChoicePoint = null
	while not game.game_over and steps < MAX_STEPS:
		steps += 1
		if game.waiting:
			game.resume_presentation()
		elif not game.pending.is_empty():
			game.resolve_choice(answer(game, point) if planner and point != null \
				else rng.randi_range(0, game.pending.options.size() - 1))
		else:
			var actions := game.get_actions()
			if actions.is_empty():
				break
			var action := BotPlanner.best(game) if planner else Simple.choose(game, actions, rng)
			if planner:
				point = ChoicePoint.mark(game)
			game.perform(action)
	return game


## The planner's answer to the open question; it is open again afterwards.
static func answer(game: GameController, point: ChoicePoint) -> int:
	var moves := point.moves_since(game)
	var again := func() -> GameController:
		point.rebuild(game, moves)
		return game
	var best := BotPlanner.answer(game.pending.options.size(), again)
	again.call()
	return best


static func _top(losses: Dictionary) -> String:
	var best := ""
	for reason: String in losses:
		if best.is_empty() or losses[reason] > losses[best]:
			best = reason
	return "–" if best.is_empty() else "%s (%d)" % [best, losses[best]]
