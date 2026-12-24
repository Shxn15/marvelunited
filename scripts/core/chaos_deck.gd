extends RefCounted
## Only the challenge places a persistent pawn. A hero can also draw from this
## deck on their own. Keep the deck and decisions in the normal save/replay state.
const Table := preload("res://scripts/core/chaos_table.gd")
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")

var enabled := false
var tile: LocationState
var pile: Array = []
var draws := 0
var last: Dictionary = {}
var seats := 0
var bets: Array = []


func setup(g: GameController) -> void:
	enabled = g.scenario.get("challenges", {}).get("deadpool_chaos", false)
	if enabled:
		tile = g.locations[g.rng.randi_range(0, g.locations.size() - 1)]
		_shuffle(g)
		g.log_msg("  Chaos · Der Pfeil zeigt auf %s." % tile.name)
		g._add_steps([_drop.bind(g)])


func _drop(g: GameController) -> void:
	g.cue({"kind":"chaos_setup","location":tile.index,"art":g.db.chaos.challenge,"message":tile.name})


func _shuffle(g: GameController) -> void:
	pile = range(g.db.chaos.cards.size())
	g._shuffle(pile)


func _draw(g: GameController) -> Dictionary:
	if pile.is_empty():
		_shuffle(g)
	draws += 1
	return g.db.chaos.cards[pile.pop_front()]


func at(g: GameController, location: int) -> bool:
	return enabled and tile != null and tile in g.locations and tile.index == location


func arrival(g: GameController, destination: int, distance: int) -> void:
	if not bets.is_empty():
		for bet: Dictionary in bets:
			for h: HeroState in bet:
				if h.eliminated:
					continue
				if distance == 0:
					for s in Sym.ALL:
						h.tokens[s] = 0
				elif int(bet[h]) == distance % 2:
					h.tokens[Sym.WILD] += 1
					g.log_msg("  Bettingpool · %s erhält 1 Joker." % h.name)
		bets.clear()
		if distance == 0:
			g.log_msg("  Bettingpool · Keine Bewegung. Alle Aktionsmarker verfallen.")
	if enabled and tile not in g.locations:
		tile = g.locations[posmod(tile.index, g.locations.size())]
	if at(g, destination):
		g._add_steps([encounter.bind(g, false, g.active_hero())])


func encounter(g: GameController, hero_turn: bool, who: HeroState) -> void:
	if not enabled or (hero_turn and who.ko):
		return
	resolve(g, _draw(g), hero_turn, who)


func offer_location(g: GameController, h: HeroState) -> void:
	var loc: LocationState = g.locations[h.location]
	if not h.ko and LocationEffects.available(g, loc, h):
		if loc.mandatory:
			g._add_steps([g._use_location.bind(loc, h)])
			return
		var choose := func(use: bool) -> void:
			if use:
				g._add_steps([g._use_location.bind(loc, h)])
		g.ask(loc.name + " · " + loc.end_of_turn_text, [{"label":"Ort nutzen","value":true},
			{"label":"Zug abschließen","value":false}], choose, h)


func choose_two(g: GameController, h: HeroState) -> void:
	var choices := []
	for i in 2:
		var card := _draw(g)
		choices.append({"label":card.name, "art":card.art, "details":card.text, "value":card})
	g.ask("Vierte Wand durchbrochen! Wähle eine Chaoskarte.", choices,
		func(card: Dictionary): resolve(g, card, true, h), h, "chaos_pick")


func resolve(g: GameController, card: Dictionary, hero_turn: bool, who: HeroState) -> void:
	var origin := tile.index if enabled and tile in g.locations else who.location
	var distance := g.rng.randi_range(1, 6) if str(card.steps) == "roll" else int(card.steps)
	if card.id == "carpool":
		distance = g.locations.size() / 2
	var loc: LocationState = g.locations[(origin + distance) % g.locations.size()]
	if enabled:
		tile = loc
	last = card
	g.log_msg("  Chaos · %s → %s (%d) · %s" % [card.name, loc.name, distance, card.text])
	g.cue({"kind":"chaos","title":card.name, "art":card.art, "message":card.text, "location":loc.index,
		"from":origin, "steps":distance, "placed":enabled, "name":loc.name})
	g._add_steps([_effect.bind(g, card.id, loc, hero_turn, who)])


func _effect(g: GameController, key: String, loc: LocationState, hero_turn: bool, who: HeroState) -> void:
	if loc not in g.locations:
		return
	g.effect_location = loc.index
	match key:
		"carpool", "surprise", "out", "clock":
			_relocate(g, loc, key)
		"smash", "mayhem":
			var amount := 2 if key == "smash" else 1
			for h: HeroState in heroes(g):
				if amount == 1 or h.location == loc.index:
					g._add_steps([g.damage_hero.bind(h, amount)])
			for v in foes(g):
				if amount == 1 or v.location == loc.index:
					g._add_steps([hit_foe.bind(g, v, amount)])
			if amount == 2:
				g._add_steps([_empty.bind(g, loc)])
			else:
				for place: LocationState in g.locations:
					if g.riders:
						for t: ThreatCard in g.henchmen_at(place):
							g._add_steps([g.riders.hit.bind(g, t.id, place.index, 1)])
					elif g.can_hit_henchman(place):
						g._add_steps([HeroEffects._hit.bind(g, place.index, "henchman", 1)])
		"visit":
			g.queue_effects([{"op":"spawn", "token":Sym.CIVILIAN, "amount":2}], {"location":loc.index})
		"bets":
			var sheet := {}
			bets.append(sheet)
			for h: HeroState in heroes(g):
				g._add_steps([_bet.bind(g, h, sheet)])
		"seats":
			seats = (seats + 1) % g.heroes.size()
			g.log_msg("  Platzwechsel! Jede Person übernimmt die Figur rechts von sich.")
		"ticket":
			_empty(g, loc)
		"nothing":
			pass
		"talk":
			for h: HeroState in heroes(g):
				g._add_steps([discard_token.bind(g, h)])
			g._add_steps([_crisis.bind(g)])
		"pay":
			if hero_turn:
				Table.choose_hit(g, who, false)
			else:
				Kit.damage(g, heroes(g), 1)
		_:
			Table.play(g, key, who)


func _empty(g: GameController, loc: LocationState) -> void:
	Kit.discard_civilians(g, loc, -1)
	Kit.discard(g, loc, Sym.THUG, true)


func _bet(g: GameController, h: HeroState, sheet: Dictionary) -> void:
	g.ask("%s · Nächste Schurkenbewegung?" % h.name, [{"label":"Gerade","value":0},{"label":"Ungerade","value":1}],
		func(n: int): sheet[h] = n, h)


func _crisis(g: GameController) -> void:
	var options := []
	for target in g.crisis_tokens:
		options.append({"label":target.name, "value":target})
	g.ask("Wo entfernt ihr 1 Krise?", options, g.remove_crisis, null, "crisis")


func discard_token(g: GameController, h: HeroState) -> void:
	var options := []
	for sym in Sym.ALL:
		if h.tokens[sym] > 0:
			options.append({"label":Sym.label(sym), "value":sym})
	g.ask(h.name + " · 1 Aktionsmarker ablegen", options, func(s: String): h.tokens[s] -= 1, h)


func heroes(g: GameController) -> Array:
	return g.heroes.filter(func(h): return not h.ko and not h.eliminated)


func foes(g: GameController) -> Array:
	if g.six:
		return g.six.members.values().filter(func(m): return m.health > 0)
	return [g.villain] if g.villain.in_play else []


func hit_foe(g: GameController, v: Variant, n: int) -> void:
	if v is SixEncounter.Member:
		g.six.hit(g, v.id, n)
	elif v.in_play:
		g.damage_villain(n)


func _relocate(g: GameController, loc: LocationState, key: String) -> void:
	var n := g.locations.size()
	var dest := (loc.index + n / 2) % n if key == "out" else loc.index
	for h: HeroState in heroes(g):
		if key != "out" or h.location == loc.index:
			var target := (h.location + 1) % n if key == "clock" else dest
			if target != h.location:
				g.move_hero(h, target)
		if key == "surprise":
			h.draw_cards(1)
	for v in foes(g):
		if key != "out" or v.location == loc.index:
			var target: int = (v.location + 1) % n if key == "clock" else dest
			if target != v.location:
				move_foe(g, v, target)
		if key == "surprise":
			v.health += 2


func move_foe(g: GameController, v: Variant, target: int) -> void:
	var start: int = v.location
	if start == target:
		return
	var distance := posmod(target - start, g.locations.size())
	if v is SixEncounter.Member:
		v.location = target
		g.six.update_locations(g)
		if v.id == g.six.acting:
			g.villain.location = target
		VillainTurn.after_arrival(g, target, distance)
	else:
		g._arrive(target, distance, 1, "Chaos")
