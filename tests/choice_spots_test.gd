extends SceneTree
## Where the answers of a question lie on the table (ChoiceSpots, ChoiceMap), in random games
## with every villain: a place that is named always has the thing there, no answer gets lost and
## no two lie on the same spot, and whatever asks for a location is asked on the table. Reading
## changes nothing.
## godot --headless --path . --script res://tests/choice_spots_test.gd

const STEPS := 260
## Rarely hit in random games, so they get a question of their own.
const FIGURES := {"sinister_six": "six/", "apocalypse": "rider/", "scarlet_witch_quicksilver": "companion/"}
const DEEDS := [ChoiceSpots.MOVE, ChoiceSpots.HARM, ChoiceSpots.HELP]

## Prompts asked on the table and in the list, to see that both happen.
var _table := {}
var _list := {}
var _targets := {}


func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var villains: Array = db.villains.keys()
	villains.sort()
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	for i in villains.size() * 2:
		db.scenario = original.duplicate(true)
		db.scenario.villain = villains[i % villains.size()]
		db.scenario.heroes = range(3).map(func(k: int) -> String: return heroes[(i * 3 + k * 17) % heroes.size()])
		_play(db, 400 + i)
	_check_figures(db, original)
	_check_words(db, original)
	assert(_table.size() > 40 and _list.size() > 20, "%d on the table, %d in the list" % [_table.size(), _list.size()])
	for target: String in [ChoiceSpots.PLACE, ChoiceSpots.THREAT, ChoiceSpots.VILLAIN, Sym.THUG, Sym.CIVILIAN, "six", "rider", "companion"]:
		assert(_targets.has(target), "never seen: " + target)
	print("CHOICE_SPOTS_OK · %d questions on the table, %d in the list" % [_table.size(), _list.size()])
	quit(0)


func _play(db: ContentDB, game_seed: int) -> void:
	var g := GameController.new()
	g.setup(db, game_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = game_seed
	for step in STEPS:
		if g.game_over:
			break
		if not g.pending.is_empty():
			_check(g, step % 29 == 0)
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			continue
		var actions := g.get_actions()
		if actions.is_empty():
			break
		g.perform(actions[rng.randi_range(0, actions.size() - 1)])
	g.abandon()


func _check(g: GameController, closely: bool) -> void:
	var before := hash(StateCodec.encode(g)) if closely else 0
	var question := "%s: %s" % [g.villain.id, g.pending.prompt]
	var spots := ChoiceSpots.read(g)
	assert(spots.size() == g.pending.options.size(), question)
	for spot: Dictionary in spots:
		if not spot.is_empty():
			_check_spot(g, spot, question)
	var map := ChoiceMap.read(g)
	if closely:
		assert(hash(StateCodec.encode(g)) == before, "reading changed the match: " + question)
	if map == null:
		assert(g.pending.kind != "location" or ChoiceMap.MAX_PLAIN < spots.count({}), "a location in a list: " + question)
		_list[_words(g)] = true
		return
	_table[_words(g)] = true
	assert(g.pending.kind in ChoiceMap.KINDS, question)
	var seen := {}
	var places := {}
	for spot: ChoiceMap.Spot in map.spots:
		seen[spot.option] = true
		places["%d %s %d" % [spot.location, spot.target, spot.slot]] = true
		_targets[spot.target.get_slice("/", 0)] = true
		assert(not spot.title.is_empty() and "%" not in spot.title + spot.effect, question)
		assert(spot.target != ChoiceSpots.PLACE or not spot.effect.is_empty(), "nothing said about it: " + question)
		assert(is_same(map.of_option(spot.option), spot))
	assert(places.size() == map.spots.size(), "two answers on one spot: " + question)
	for option: int in map.plain:
		seen[option] = true
	assert(seen.size() == g.pending.options.size(), "an answer is lost: " + question)


func _words(g: GameController) -> String:
	return str(g.pending.prompt).get_slice(" · ", 0)


func _check_spot(g: GameController, spot: Dictionary, question: String) -> void:
	assert(spot.deed in DEEDS, question)
	assert(spot.location >= 0 and spot.location < g.locations.size(), question)
	var loc: LocationState = g.locations[spot.location]
	var id := str(spot.target).get_slice("/", 1)
	match str(spot.target).get_slice("/", 0):
		ChoiceSpots.PLACE:
			pass
		Sym.THUG, Sym.CIVILIAN:
			var there := range(loc.tokens.size()).filter(func(i: int) -> bool: return loc.matches(i, spot.target))
			assert(not there.is_empty() and (spot.slot < 0 or spot.slot < loc.tokens.size()), "no token there: " + question)
		ChoiceSpots.THREAT:
			assert(loc.threat != null and (loc.has_active_threat() or loc.hidden_threat), "no threat there: " + question)
		ChoiceSpots.CRISIS:
			assert(int(g.crisis_tokens.get(loc, 0)) > 0, "no crisis there: " + question)
		ChoiceSpots.VILLAIN:
			assert(g.villain.in_play and g.villain.location == spot.location, "no villain there: " + question)
		"hero":
			assert(g.heroes[int(id)].location == spot.location, question)
		"six":
			assert(g.six != null and g.six.members[id].location == spot.location, question)
		"rider":
			assert(g.riders != null and int(g.riders.pawns[id]) == spot.location, question)
		"companion":
			assert(g.figures_at(spot.location).any(func(c: VillainCompanion) -> bool: return c.id == id), question)
		_:
			assert(false, "unknown target %s: %s" % [spot.target, question])


## Enemies with figures of their own beside a thug: the answer is the figure, not the location.
func _check_figures(db: ContentDB, original: Dictionary) -> void:
	for id: String in FIGURES:
		db.scenario = original.duplicate(true)
		db.scenario.villain = id
		var g := GameController.new()
		g.setup(db, 72)
		var hero := g.active_hero()
		g.villain_damageable = true
		for member: SixEncounter.Member in (g.six.members.values() if g.six else []):
			member.covered.fill(true)
		var figures := 0
		for loc: LocationState in g.locations:
			loc.tokens.assign([Sym.THUG])
			var there := HeroEffects._targets(g, loc.index, 1).size()
			if there < 2:
				continue
			g.pending = {}
			HeroEffects._attack(g, hero, loc.index, 1)
			_check(g, false)
			var map := ChoiceMap.read(g)
			assert(map.spots.size() == there and map.plain.is_empty() and map.alone_at(loc.index) == null, id)
			figures += map.spots.filter(func(s: ChoiceMap.Spot) -> bool: return s.is_figure() and s.target.begins_with(FIGURES[id])).size()
			assert(map.spots.all(func(s: ChoiceMap.Spot) -> bool: return s.deed == ChoiceSpots.HARM and s.effect == "1 Angriff"), id)
		assert(figures > 0, "no figure to hit: " + id)
		g.pending = {}
		g.abandon()


## What the player reads: the name of the thing, and below it what the answer does.
func _check_words(db: ContentDB, original: Dictionary) -> void:
	db.scenario = original.duplicate(true)
	var g := GameController.new()
	g.setup(db, 5)
	var hero := g.active_hero()
	var here: LocationState = g.locations[hero.location]
	var places := func() -> Array:
		return [0, 1].map(func(i: int) -> Dictionary: return {"label": g.locations[i].name, "value": i})
	var none := func(_value: Variant) -> void: pass
	g.ask("Wohin?", places.call(), none, hero, "location")
	var map := ChoiceMap.read(g)
	assert(map.spots[1].title == g.locations[1].name and map.spots[1].effect == "Hierher bewegen" and map.spots[1].deed == ChoiceSpots.MOVE)
	assert(is_same(map.alone_at(1), map.spots[1]) and map.alone_at(3) == null)
	g.pending = {}
	g.ask("Wo helfen?", places.call(), none, hero, "location", ChoiceSpots.help("+1 Zivilist"))
	map = ChoiceMap.read(g)
	assert(map.spots[0].effect == "+1 Zivilist" and map.spots[0].deed == ChoiceSpots.HELP)
	g.pending = {}
	# What the label says beside the name of the location comes first.
	var options: Array = places.call()
	options[0].label += " · 2 Handlanger"
	options.append({"label": "Fertig", "value": -1})
	g.ask("Wo angreifen?", options, none, hero, "location", ChoiceSpots.attacks(2))
	map = ChoiceMap.read(g)
	assert(map.spots[0].effect == "2 Handlanger" and map.spots[1].effect == "2 Angriffe" and map.spots[1].deed == ChoiceSpots.HARM)
	assert(map.plain == [2])
	g.pending = {}
	# The same location twice is no choice between things on the table, nor is a card.
	options = places.call() + places.call()
	g.ask("Doppelt?", options, none, hero, "location")
	assert(ChoiceMap.read(g) == null)
	g.pending = {}
	g.ask("Welche Karte?", [{"label": "A", "value": 0}, {"label": "B", "value": 1}], none, hero, "option")
	assert(ChoiceMap.read(g) == null)
	g.pending = {}
	# One certain token, by its field.
	here.tokens.assign([Sym.CIVILIAN, Sym.CIVILIAN])
	g.ask("Wen?", [0, 1].map(func(i: int) -> Dictionary: return {"label": "Zivilist", "value": {"loc": here, "slot": i}}), none, hero, "option")
	map = ChoiceMap.read(g)
	assert(map.spots[0].slot == 0 and map.spots[1].slot == 1 and map.spots[1].target == Sym.CIVILIAN and map.alone_at(here.index) == null)
	g.pending = {}
	# "Take the damage yourself" is the figure of the hero who is asked.
	here.tokens.assign([Sym.THUG])
	g.ask("Schaden umleiten", ChoiceSpots.at(here.index, [{"label": "Handlanger", "value": "thug"}, {"label": "Selbst", "value": "self"}]), none, hero, "option")
	map = ChoiceMap.read(g)
	assert(map.spots[1].target == "hero/%d" % hero.index and map.spots[1].location == hero.location and map.spots[1].is_figure())
	g.pending = {}
	g.abandon()
