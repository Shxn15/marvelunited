extends SceneTree
## StateCodec: a match encoded mid-game, written and read with store_var/get_var and
## decoded into a freshly set-up table plays on exactly like the original, for every
## villain, in solo and in the Gauntlet; a busy table is not encoded; data from a
## newer or broken save is refused without touching the table.

const Bot := preload("res://tests/bot.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const PATH := "user://state_codec_test.bin"


func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var villains: Array = db.villains.keys()
	villains.sort()
	var checked := 0
	for i in villains.size():
		db.scenario = original.duplicate(true)
		db.scenario.villain = villains[i]
		db.scenario.heroes = [heroes[i % heroes.size()], heroes[(i + 9) % heroes.size()], heroes[(i + 17) % heroes.size()]]
		checked += _round_trip(db, 40 + i, villains[i])
	db.scenario = original.duplicate(true)
	db.scenario.heroes = ["hawkeye", "spider_ham", "okoye"]
	db.scenario["solo"] = true
	checked += _round_trip(db, 5, "solo")
	db.scenario = original.duplicate(true)
	db.scenario.heroes = ["iron_man", "black_widow"]
	assert(Campaign.configure(db, {}, "ebony_maw"))
	checked += _round_trip(db, 6, "gauntlet")
	# A few of these matches are over before the save point.
	assert(checked >= villains.size() - 6, "only %d matches reached a save point" % checked)
	# A waiting choice has callbacks: not encodable.
	db.scenario = original.duplicate(true)
	var busy := GameController.new()
	busy.setup(db, 3)
	busy.pending = {"options": [{}], "callback": func(_v: Variant) -> void: pass}
	var codec := StateCodec.new()
	assert(StateCodec.encode(busy, codec).is_empty() and codec.error == "busy")
	# Unusable data is refused and leaves the table as it was.
	var fresh := GameController.new()
	fresh.setup(db, 3)
	var before := str(fresh.log_lines) + str(fresh.heroes.map(func(h: HeroState) -> int: return h.hand.size()))
	assert(not StateCodec.decode(fresh, {}))
	assert(not StateCodec.decode(fresh, {"version": StateCodec.VERSION + 1, "objects": [], "containers": []}))
	assert(not StateCodec.decode(fresh, {"version": StateCodec.VERSION, "objects": [{}, {"script": "res://missing.gd"}], "containers": []}))
	assert(str(fresh.log_lines) + str(fresh.heroes.map(func(h: HeroState) -> int: return h.hand.size())) == before)
	# A waiting choice's callback holds its table: release both.
	busy.abandon()
	fresh.abandon()
	_choice_point(db, original)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("%d matches restored identically" % checked)
	print("STATE_CODEC_OK")
	quit(0)


## ChoicePoint: a waiting choice rebuilt from the last idle table and the moves since
## is the same choice, and answering it plays on exactly like the original.
func _choice_point(db: ContentDB, original: Dictionary) -> void:
	var found := 0
	for seed_value in range(1, 40):
		db.scenario = original.duplicate(true)
		var game := GameController.new()
		game.setup(db, seed_value)
		var twin := GameController.new()
		twin.setup(db, seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var point: ChoicePoint = null
		for step in 300:
			if game.game_over:
				break
			if not game.pending.is_empty():
				if game.pending.options.size() > 1 and point != null:
					var moves := point.moves_since(game)
					var prompt: String = game.pending.prompt
					var log_size := game.log_lines.size()
					for k in 2:
						point.rebuild(game, moves)
						assert(game.pending.prompt == prompt and game.log_lines.size() == log_size)
					found += 1
				var pick := rng.randi_range(0, game.pending.options.size() - 1)
				game.resolve_choice(pick)
				twin.resolve_choice(pick)
				continue
			point = ChoicePoint.mark(game)
			var action := Bot.choose(game, game.get_actions(), rng)
			game.perform(action)
			twin.perform(action)
		assert(game.log_lines == twin.log_lines, "seed %d: a rebuilt choice played on differently" % seed_value)
		if found >= 5:
			return
	assert(found >= 5, "too few choices to rebuild: %d" % found)


## Plays to a hero turn, saves, restores into a new table and compares 200 more steps.
func _round_trip(db: ContentDB, seed_value: int, label: String) -> int:
	var game := GameController.new()
	game.setup(db, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var saved := false
	for step in 400:
		if game.game_over:
			break
		if not game.pending.is_empty():
			game.resolve_choice(rng.randi_range(0, game.pending.options.size() - 1))
			continue
		if step > 30 and game.phase == GameController.Phase.HERO_PLAY:
			saved = true
			break
		game.perform(Bot.choose(game, game.get_actions(), rng))
	if not saved:
		return 0
	var data := StateCodec.encode(game)
	assert(not data.is_empty(), label)
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_var(data, false)
	file.close()
	var read: Variant = FileAccess.open(PATH, FileAccess.READ).get_var(false)
	var copy := GameController.new()
	copy.setup(db, seed_value + 1000)
	assert(StateCodec.decode(copy, read), label)
	assert(copy.log_lines == game.log_lines and copy.journal == game.journal, label)
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 99
	rng_b.seed = 99
	for step in 200:
		_step(game, rng_a)
		_step(copy, rng_b)
		if game.game_over:
			break
	assert(copy.log_lines == game.log_lines, "%s plays on differently" % label)
	assert(copy.game_over == game.game_over and copy.won == game.won, label)
	return 1


static func _step(game: GameController, rng: RandomNumberGenerator) -> void:
	if game.game_over:
		return
	if not game.pending.is_empty():
		game.resolve_choice(rng.randi_range(0, game.pending.options.size() - 1))
		return
	var actions := game.get_actions()
	if not actions.is_empty():
		game.perform(Bot.choose(game, actions, rng))
