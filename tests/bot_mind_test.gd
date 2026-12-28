extends SceneTree
## BotMind (what the bot does next in a running match): it decides on a table of its own, so the
## live one stays as it is; every idea is allowed there; it copes with questions before the first
## turn, all kinds of matches, commands of the training room and a match from an older version. And
## who decides: GameState.bot_decides() with one or all heroes in the bot's hands.

const Report := preload("res://tests/balance_report.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const Places := preload("res://tests/base_match.gd")
const TEAM := ["iron_man", "black_widow", "captain_america"]

var db := ContentDB.new()
var original: Dictionary
var ideas := {"play": 0, "action": 0, "end_turn": 0, "choice": 0, "first": 0}


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_check_who_decides()
	_play(_match("nimrod", "normal"), "nimrod")
	for villain: String in ["ultron", "sinister_six", "deadpool", "magik_phoenix"]:
		_play(_match(villain, "normal"), villain, 45)
	_play(_match("red_skull", "solo"), "solo", 45)
	_play(_match("black_dwarf", "gauntlet"), "gauntlet", 45)
	_check_training()
	_check_stale()
	_check_early_question()
	print(ideas)
	assert(ideas.values().all(func(count: int) -> bool: return count > 0))
	print("BOT_MIND_OK")
	quit(0)


func _match(villain: String, mode: String, seed_value := 77) -> GameController:
	db.scenario = original.duplicate(true)
	assert(Report._configure(db, mode, villain, TEAM))
	if db.scenario.get("location_pool", []).is_empty():
		db.scenario["location_pool"] = Places.original_pool()
	var game := GameController.new()
	game.setup(db, seed_value)
	return game


## A match in which every decision comes from the mind, to its end or for `steps` decisions.
func _play(game: GameController, what: String, steps := 1000) -> void:
	var mind := BotMind.new(db)
	var time := 0
	var count := 0
	while not game.game_over and count < steps:
		var before := _digest(game)
		var started := Time.get_ticks_usec()
		var idea := mind.think(BotMind.situation(game))
		time += Time.get_ticks_usec() - started
		assert(_digest(game) == before, "%s: thinking changed the match" % what)
		assert(idea.size() == 1, "%s: no idea at step %d" % [what, count])
		_act(game, idea, what)
		count += 1
	assert(game.game_over or steps < 1000, "%s does not end" % what)
	print("%s: %d Entscheidungen, %.0f ms je Entscheidung, %d Einträge" % [what, count, time / 1000.0 / count, game.journal.size()])
	game.abandon()


func _act(game: GameController, idea: Dictionary, what: String) -> void:
	var known := game.journal.size()
	if idea.has("choice"):
		ideas.choice += 1
		if known == 0 or not game.journal.any(func(e: Dictionary) -> bool: return e.has("action")):
			ideas.first += 1
		game.resolve_choice(idea.choice)
	else:
		ideas["play" if idea.action.kind == "play" else "end_turn" if idea.action.kind == "end_turn" else "action"] += 1
		game.perform(idea.action)
	assert(game.journal.size() == known + 1, "%s: %s is not allowed" % [what, idea])


func _digest(game: GameController) -> String:
	return str(StateCodec.encode(game)) if not game.is_busy() else str([game.log_lines, game.pending.prompt, game.pending.options.size(), game.rng.state, game.journal])


func _check_who_decides() -> void:
	var game := _match("ultron", "normal")
	assert(not game.bot_decides() and not game.locked())
	game.bot_heroes = [1]
	assert(not game.bot_decides(), "it is the turn of another hero")
	game.current_hero = 1
	assert(game.bot_decides() and game.locked())
	# Players are locked out, the bot is not.
	var play: Dictionary = game.get_actions()[0]
	game.perform(play)
	assert(game.journal.is_empty())
	game.unlocked(game.perform.bind(play))
	assert(game.journal.size() == 1 and not game._replaying)
	# A question belongs to the hero it names, else to the one whose turn it is.
	var options := [{"label": "a", "value": 0}, {"label": "b", "value": 1}]
	var none := func(_value: Variant) -> void: pass
	game.pending = {}
	game.ask("?", options, none, game.heroes[0])
	assert(not game.bot_decides())
	game.pending = {}
	game.ask("?", options, none)
	assert(game.bot_decides())
	# Between the turns the people decide as long as one of them plays.
	game.phase = GameController.Phase.VILLAIN
	assert(not game.bot_decides())
	game.bot_heroes = [0, 1, 2]
	assert(game.bot_plays_all() and game.bot_decides())
	game.resolve_choice(0)
	assert(not game.pending.is_empty())
	game.pending = {}
	assert(not game.bot_decides(), "nothing to decide")
	game.phase = GameController.Phase.HERO_ACTIONS
	game.spectator = true
	assert(not game.bot_decides() and game.locked())
	game.abandon()


## The training room writes its commands into the same journal.
func _check_training() -> void:
	db.scenario = original.duplicate(true)
	Report._configure(db, "normal", "ultron", TEAM)
	db.scenario["training"] = true
	var game := GameController.new()
	game.setup(db, 77)
	game.training_command({"kind": "damage", "hero": 0, "amount": 1})
	_play(game, "training", 25)


## Continued from the state of an older version: the journal leads to another table.
func _check_stale() -> void:
	var game := _match("ultron", "normal")
	game.log_msg("Ein Satz, den es heute nicht mehr gibt.")
	assert(BotMind.new(db).think(BotMind.situation(game)).is_empty())
	game.journal_stale = true
	var idea := BotMind.new(db).think(BotMind.situation(game))
	assert(idea.has("action"))
	_act(game, idea, "stale")
	# In the middle of a question there is no state to start from: the plain answer.
	game.ask("?", [{"label": "a", "value": 0}, {"label": "b", "value": 1}], func(_value: Variant) -> void: pass)
	assert(BotMind.new(db).think(BotMind.situation(game)).is_empty())
	assert(BotMind.fallback(game) == {"choice": 0})
	game.pending = {}
	assert(game.get_actions().has(BotMind.fallback(game).action))
	game.abandon()


## The villain's first turn can ask before anybody has acted.
func _check_early_question() -> void:
	for seed_value in range(1, 200):
		var game := _match("venom", "normal", seed_value)
		if not game.pending.is_empty():
			var idea := BotMind.new(db).think(BotMind.situation(game))
			assert(idea.has("choice"), "no answer to: " + str(game.pending.prompt))
			_act(game, idea, "early")
			game.abandon()
			return
		game.abandon()
	assert(false, "no match with an early question")
