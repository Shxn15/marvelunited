extends SceneTree
## Shared fixture of the Multiverse tests: a table on the locations of the set and short ways to play on it.

const PLACES := ["niffleheim", "muspelheim", "london", "kun_lun", "project_pegasus", "alchemax_headquarters", "tva_headquarters", "united_nations_headquarters"]
var db := ContentDB.new()
var original: Dictionary


func prepare() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)


func _game(heroes: Array, villain := "ultron", rules := {}, training := true, seed_value := 17) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":villain, "heroes":heroes, "challenges":rules, "training":training, "location_pool":PLACES.duplicate()}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	_settle(g)
	return g


func _settle(g: GameController, prefer := []) -> void:
	g.process()
	for i in 300:
		if g.waiting:
			g.resume_presentation()
		elif g.pending.is_empty() or g.game_over:
			return
		else:
			var pick := 0
			for word: String in prefer:
				for k in g.pending.options.size():
					if word in str(g.pending.options[k].label):
						pick = k
			g.resolve_choice(pick)


## An empty table with everybody at location 0 and the villain at 3.
func _clear(g: GameController) -> void:
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.marked_slots.clear()
		loc.slots = 8
		loc.threat = null
		loc.hero_starts = {}
		loc.end_of_turn_effects = []
	for h: HeroState in g.heroes:
		h.location = 0
	g.villain.location = 3


func _step(g: GameController, step: Callable, prefer := []) -> void:
	g._add_steps([step])
	_settle(g, prefer)


func _rule(g: GameController, rule: String, location := -1, prefer := []) -> void:
	_step(g, g.effects.execute.bind(g, {"op":"villain_rule", "rule":rule}, {"location":location if location >= 0 else g.villain.location}), prefer)


## Lets `h` start a turn of his own.
func _turn(g: GameController, h: HeroState, prefer := []) -> void:
	g.current_hero = h.index
	_step(g, g._start_hero_turn, prefer)


func _card(h: HeroState, symbols: Array, special := false) -> HeroCard:
	var data := {"id":"fixture", "name":"Fixture", "symbols":symbols}
	if special:
		data.special = {"text":"Fixture", "effects":[{"op":"log", "text":"fixture"}]}
	return HeroCard.from_dict(data, h.id)


func _play(g: GameController, h: HeroState, symbols: Array, special := false) -> void:
	g.current_hero = h.index
	g.turn = {}
	g.phase = GameController.Phase.HERO_PLAY
	h.hand.push_front(_card(h, symbols, special))
	g.perform({"kind":"play", "index":0})
	_settle(g)


func _do(g: GameController, kind: String, prefer := [], extra := {}) -> bool:
	for a: Dictionary in g.get_actions():
		if a.kind == kind and extra.keys().all(func(k: String) -> bool: return a.get(k) == extra[k]):
			g.perform(a)
			_settle(g, prefer)
			return true
	return false
