extends SceneTree
## The planning bot (tests/planner_bot.gd): its look-ahead over cards, actions and
## choices (ChoicePoint) leaves the table exactly as it was, and on a fixed sample it
## wins clearly more often than the simple bot.

const Planner := preload("res://tests/planner_bot.gd")
const Report := preload("res://tests/balance_report.gd")
const VILLAINS := ["red_skull", "ultron", "venom"]
const GAMES := 6


func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	_check_lookahead(db)
	var original: Dictionary = db.scenario.duplicate(true)
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var wins := {"simple": 0, "planner": 0}
	var missions := {"simple": 0, "planner": 0}
	for villain_id: String in VILLAINS:
		for g in GAMES:
			var team: Array = []
			for i in 2 + g % 3:
				team.append(heroes[(g * 5 + i * 7) % heroes.size()])
			for bot: String in wins:
				db.scenario = original.duplicate(true)
				Report._configure(db, "normal", villain_id, team)
				var game := Report._play(db, 500 + g * 17, bot)
				assert(game.game_over, "%s/%d/%s does not end" % [villain_id, g, bot])
				wins[bot] += 1 if game.won else 0
				missions[bot] += game.missions_completed
	print("Siege einfach %d, Planer %d · Missionen einfach %d, Planer %d (von %d Partien)" % [wins.simple,
		wins.planner, missions.simple, missions.planner, VILLAINS.size() * GAMES])
	assert(wins.planner >= wins.simple + 2, "planner bot is not stronger")
	assert(missions.planner > missions.simple)
	print("PLANNER_BOT_OK")
	quit(0)


## Trying cards and actions must not change the match: same log, hands, board, dice.
func _check_lookahead(db: ContentDB) -> void:
	var game := GameController.new()
	game.setup(db, 77)
	var rng := RandomNumberGenerator.new()
	var checked := 0
	var choices := 0
	for step in 300:
		if game.game_over:
			break
		if not game.pending.is_empty():
			var waiting := _digest(game) + str(game.pending.options.map(func(o: Dictionary) -> String: return str(o.label)))
			var pick := Planner.choose_option(game, rng)
			assert(_digest(game) + str(game.pending.options.map(func(o: Dictionary) -> String: return str(o.label))) == waiting,
				"trying the options changed the table at step %d" % step)
			assert(pick >= 0 and pick < game.pending.options.size())
			choices += 1
			game.resolve_choice(pick)
			continue
		var actions := game.get_actions()
		var before := _digest(game)
		var action := Planner.choose(game, actions, rng)
		assert(_digest(game) == before, "look-ahead changed the table at step %d" % step)
		assert(actions.has(action))
		checked += 1
		game.perform(action)
	assert(checked > 50)
	assert(choices > 0, "no choice was tried")
	Planner.forget(game)


static func _digest(game: GameController) -> String:
	var state: Array = [game.phase, game.current_hero, game.rng.state, game.storyline.size(), game.log_lines.size(),
		game.missions, game.villain.health, game.villain.location, game.crisis_tokens.size(), game.is_busy()]
	for hero: HeroState in game.heroes:
		state.append([hero.location, hero.hand.map(func(c: HeroCard) -> String: return c.name), hero.deck.size(), hero.ko])
	for loc: LocationState in game.locations:
		state.append([loc.tokens, loc.has_active_threat(), loc.threat.progress if loc.threat else {}])
	return str(state) + "\n".join(game.log_lines)
