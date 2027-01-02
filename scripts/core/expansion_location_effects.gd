extends RefCounted
## Location-specific optional effects. All choices use the controller journal.
const OPS := ["gather_heroes", "cycle_hand", "draw_if_low", "add_people", "location_move_other", "move_group", "location_attack", "bridge_rescue", "trade_token_draw", "free_threat_token", "sacrifice_for_threat", "discard_for_attack", "wild_per_hero", "move_thanos", "swap_two_story_cards", "trade_token_two", "gain_token_choice", "strike_anywhere", "nearby_other_draw", "discard_for_delay", "discard_defeat_henchman", "pay_interrogate", "discard_for_tokens", "draw_then_discard", "mojo_show", "civilian_strike", "school_support", "discard_token", "exchange_tokens", "must_discard_card"]


static func register_into(library: EffectLibrary) -> void:
	for op in OPS:
		library.register(op, execute.bind(op))


static func _other_heroes(game: GameController, hero: HeroState, only_here := false) -> Array:
	var result := []
	for h in game.other_heroes(hero):
		if (not only_here or h.location == hero.location):
			result.append({"label": h.name, "value": h})
	return result


static func _places(game: GameController, excluded := -1, needs_room := false) -> Array:
	var result := []
	for loc in game.locations:
		if loc.index != excluded and (not needs_room or loc.free_slots() > 0):
			result.append({"label": loc.name, "value": loc.index, "location": loc.index})
	return result


static func _threats(game: GameController, needs_token := false) -> Array:
	if game.villain.behaviour.protects_threats(game):
		return []
	if game.riders:
		return [] if needs_token else _henchmen(game)
	var result := []
	for loc in game.locations:
		if not loc.has_active_threat() or game.threat_kept(loc) or (needs_token and loc.threat.henchman):
			continue
		if needs_token and not Sym.ACTIONS.any(func(s): return loc.threat.needs(s)):
			continue
		result.append({"label": loc.name + " · " + loc.threat.name, "value": loc.index, "location": loc.index, "target": ChoiceSpots.THREAT})
	return result


## `owner`: only the cards of this hero.
static func _story_options(game: GameController, except := -1, owner: HeroState = null) -> Array:
	var result := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if i != except and entry.type == "hero" and not entry.get("facedown", false) and (owner == null or entry.hero == owner):
			result.append({"label": "#%d · %s · %s" % [i + 1, entry.hero.name, entry.card.name], "value": i, "details": entry.card.describe(), "card": entry.card})
	return result


static func available(game: GameController, loc: LocationState, hero: HeroState, effect: Dictionary) -> bool:
	match str(effect.get("op", "")):
		"gather_heroes":
			return _other_heroes(game, hero).any(func(o): return o.value.location != loc.index)
		"cycle_hand", "discard_for_attack":
			return not hero.hand.is_empty()
		"draw_if_low":
			return hero.hand.size() in [1, 2] and not hero.deck.is_empty()
		"location_move_other":
			return not _other_heroes(game, hero).is_empty()
		"location_attack":
			return not HeroEffects._targets(game, loc.index, 1).is_empty()
		"add_people":
			return not _places(game, -1, true).is_empty()
		"bridge_rescue":
			return not _places(game, -1, true).is_empty()
		"trade_token_draw":
			return hero.total_tokens() > 0 and not hero.deck.is_empty()
		"trade_token_two":
			return p_tokens(hero, effect.get("pay", Sym.ALL)) > 0
		"discard_for_delay":
			return hero.hand.size() >= int(effect.get("amount", 2))
		"discard_defeat_henchman":
			return not hero.hand.is_empty() and not _henchmen(game).is_empty()
		"pay_interrogate":
			return (not hero.hand.is_empty() or hero.total_tokens() > 0) and game._has_normal_plans()
		"discard_for_tokens":
			return not hero.hand.is_empty()
		"draw_then_discard":
			return not hero.hand.is_empty() or not hero.deck.is_empty()
		"mojo_show":
			return _performed(game, loc.index) >= int(effect.get("needed", 3)) or not hero.hand.is_empty()
		"free_threat_token":
			return (not effect.get("discard", false) or not hero.hand.is_empty()) and (not _threats(game, true).is_empty() or (not effect.get("discard", false) and Sym.ACTIONS.any(game.gauntlet.needs)))
		"sacrifice_for_threat":
			return not _other_heroes(game, hero, true).is_empty() and not _threats(game).is_empty()
		"wild_per_hero":
			return not _other_heroes(game, hero, true).is_empty()
		"move_thanos":
			return game.villain.id == str(effect.get("villain", "")) and game.villain.location != loc.index
		"swap_two_story_cards":
			return _story_options(game, -1, hero if effect.get("own", false) else null).size() >= 2
		"gain_token_choice":
			return not effect.get("with_hero", false) or not _other_heroes(game, hero, true).is_empty()
		"strike_anywhere":
			return not _strike_targets(game).is_empty()
		"nearby_other_draw":
			return not _nearby_drawers(game, hero, loc.index).is_empty()
		"civilian_strike":
			return loc.count(Sym.CIVILIAN) > 0 and not _nearby_strikes(game, loc.index).is_empty()
		"school_support", "exchange_tokens":
			return not _other_heroes(game, hero, true).is_empty()
		"discard_token":
			return hero.total_tokens() > 0
		"must_discard_card":
			return not hero.hand.is_empty()
	return true


## Heroic and attack actions the active hero paid at `index` this turn (HeroActions._pay).
static func _performed(game: GameController, index: int) -> int:
	return int(game.turn.get("performed_at", {}).get(index, 0))


## A hand card that must go under the deck (no option to decline).
static func _must_discard(game: GameController, hero: HeroState, title: String) -> void:
	if hero.hand.is_empty():
		return
	game.ask(title + " · Handkarte unter das Deck legen", _hand_options(hero), func(i: int): _discard(game, hero, i), hero, "option")


## Action tokens of the kinds in `kinds` the hero holds.
static func p_tokens(hero: HeroState, kinds: Array) -> int:
	var n := 0
	for s in kinds:
		n += int(hero.tokens.get(s, 0))
	return n


## Hellfire Club Building: henchmen anywhere.
static func _henchmen(game: GameController) -> Array:
	var result := []
	for loc in game.locations:
		for t: ThreatCard in game.henchmen_at(loc):
			if game.villain.behaviour.keeps_threat(game, t):
				continue
			result.append({"label":loc.name + " · " + t.name, "value":t if game.riders else loc.index, "location":loc.index,
				"target": "rider/" + t.id if game.riders else ChoiceSpots.THREAT})
	return result


## Cape Citadel: thugs and henchmen here or next door, one damage.
static func _nearby_strikes(game: GameController, here: int) -> Array:
	var nearby: Array = [here] + game.neighbors(here)
	return _strike_targets(game).filter(func(o: Dictionary) -> bool: return int(o.location) in nearby)


## Adirondack Mountains: pass action tokens either way, one at a time, until done.
static func _exchange(game: GameController, hero: HeroState, other: HeroState) -> void:
	var options := []
	for symbol in Sym.ALL:
		if int(hero.tokens.get(symbol, 0)) > 0:
			options.append({"label":"%s-Marker an %s geben" % [Sym.label(symbol), other.name], "value":{"from":hero, "to":other, "symbol":symbol}, "picture":symbol})
		if int(other.tokens.get(symbol, 0)) > 0:
			options.append({"label":"%s-Marker von %s nehmen" % [Sym.label(symbol), other.name], "value":{"from":other, "to":hero, "symbol":symbol}, "picture":symbol})
	if options.is_empty():
		return
	options.append({"label":"Fertig", "value":{}})
	game.ask("Aktionsmarker tauschen", options, func(move: Dictionary) -> void:
		if move.is_empty():
			return
		var symbol: String = move.symbol
		move.from.tokens[symbol] -= 1
		move.to.tokens[symbol] = int(move.to.tokens.get(symbol, 0)) + 1
		game.log_msg("  %s gibt %s 1 %s-Marker." % [move.from.name, move.to.name, Sym.label(symbol)])
		_exchange(game, hero, other), hero, "option")


## Xavier's School: the other hero draws up to 3 cards or takes one action token.
static func _support(game: GameController, hero: HeroState, other: HeroState) -> void:
	var options := []
	if other.hand.size() < 3 and not other.deck.is_empty():
		options.append({"label":"Karten ziehen bis 3", "value":"", "picture":ChoiceSpots.CARD, "hero_id":other.id})
	for symbol in [Sym.MOVE, Sym.HEROIC, Sym.ATTACK]:
		options.append({"label":Sym.label(symbol) + "-Marker", "value":symbol})
	var give := func(choice: String) -> void:
		if choice.is_empty():
			var n := other.draw_cards(3 - other.hand.size())
			game.log_msg("  %s zieht %d Karte(n)." % [other.name, n])
		else:
			_gain(game, other, choice)
	game.ask("%s · Karten oder Aktionsmarker?" % other.name, options, give, hero, "option")


## Asteroid M: thugs and henchmen anywhere, one damage.
static func _strike_targets(game: GameController) -> Array:
	var result := []
	for loc in game.locations:
		if loc.count(Sym.THUG) > 0 and game._person_cost(loc, Sym.THUG) <= 1:
			result.append({"label":loc.name + " · Handlanger", "value":{"location":loc.index, "kind":"thug"}, "location":loc.index})
		if game.riders:
			for t: ThreatCard in game.henchmen_at(loc):
				result.append({"label":loc.name + " · " + t.name, "value":{"location":loc.index,"kind":"rider/"+t.id},"location":loc.index})
		elif game.can_hit_henchman(loc):
			result.append({"label":loc.name + " · " + loc.threat.name, "value":{"location":loc.index, "kind":"henchman"}, "location":loc.index})
	return result


## Muir Island: other heroes here or next door who can draw.
static func _nearby_drawers(game: GameController, hero: HeroState, here: int) -> Array:
	var places: Array = [here] + game.neighbors(here)
	return _other_heroes(game, hero).filter(func(o): return o.value.location in places and not o.value.deck.is_empty())


static func _gain(game: GameController, hero: HeroState, symbol: String, amount := 1) -> void:
	hero.tokens[symbol] = int(hero.tokens.get(symbol, 0)) + amount
	game.log_msg("  %s erhält %d × %s." % [hero.name, amount, Sym.label(symbol)])


static func _hand_options(hero: HeroState, optional := false) -> Array:
	var result := []
	for i in hero.hand.size():
		var card: HeroCard = hero.hand[i]
		var option := {"label": card.name + " · " + Sym.list_text(card.symbols), "value": i, "details": card.describe(), "card_index": i, "card": card}
		result.append(option)
	if optional:
		result.append({"label": "Fertig / überspringen", "value": -1})
	return result


static func _discard(game: GameController, hero: HeroState, index: int) -> void:
	var card: HeroCard = hero.hand.pop_at(index)
	hero.deck.put_bottom(card)
	game.villain.behaviour.on_card_discarded(game, card)
	game.log_msg("  %s legt „%s“ unter das Deck." % [hero.name, card.name])


static func _cycle(game: GameController, hero: HeroState, count: int) -> void:
	if hero.hand.is_empty():
		hero.draw_cards(count)
		return
	var choose := func(index: int):
		if index < 0:
			hero.draw_cards(count)
		else:
			_discard(game, hero, index)
			_cycle(game, hero, count + 1)
	game.ask("Valhalla · Handkarte ablegen oder fertig", _hand_options(hero, true), choose, hero, "option")


## Optional cost: `count` hand cards under the deck, then `done`. Only the first card can
## be declined, so a started payment is never wasted.
static func _pay_cards(game: GameController, hero: HeroState, count: int, done: Callable, optional := true) -> void:
	if count <= 0:
		done.call()
		return
	var pay := func(i: int):
		if i < 0:
			return
		_discard(game, hero, i)
		_pay_cards(game, hero, count - 1, done, false)
	game.ask("Handkarte unter das Deck legen (%d übrig)" % count, _hand_options(hero, optional), pay, hero, "option")


static func _gather(game: GameController, hero: HeroState, here: int) -> void:
	var options := _other_heroes(game, hero).filter(func(o): return o.value.location != here)
	if options.is_empty():
		return
	options.append({"label": "Fertig", "value": null})
	var choose := func(other):
		if other != null:
			game.move_hero(other, here)
			_gather(game, hero, here)
	game.ask("Welchen Helden hierher versetzen?", options, choose, hero, "hero", ChoiceSpots.move())


static func _add_people(game: GameController, hero: HeroState, target: int, remaining: int) -> void:
	if remaining <= 0 or game.game_over or game.locations[target].free_slots() <= 0:
		return
	var choose := func(token: String):
		if token.is_empty():
			return
		game.place_token(target, token)
		if remaining > 1:
			game._add_steps([_add_people.bind(game, hero, target, remaining - 1)])
	game.ask("Welchen Marker hinzufügen?", [{"label":"Zivilist","value":Sym.CIVILIAN},{"label":"Handlanger","value":Sym.THUG},{"label":"Fertig","value":""}], choose, hero, "token")


static func _choose_gain(game: GameController, hero: HeroState, remaining: int) -> void:
	if remaining <= 0:
		return
	var options := []
	for s in Sym.ACTIONS:
		options.append({"label":Sym.label(s),"value":s})
	var choose := func(s: String):
		_gain(game, hero, s)
		_choose_gain(game, hero, remaining - 1)
	game.ask("Welchen Aktionsmarker erhalten?", options, choose, hero, "token")


static func _trade(game: GameController, hero: HeroState, draw: bool, kinds: Array = Sym.ALL) -> void:
	var options := []
	for s in kinds:
		if int(hero.tokens.get(s, 0)) > 0:
			options.append({"label":Sym.label(s),"value":s})
	var choose := func(s: String):
		hero.tokens[s] -= 1
		game.log_msg("  %s gibt einen %s-Marker ab." % [hero.name, Sym.label(s)])
		if draw:
			hero.draw_cards(1)
		else:
			_choose_gain(game, hero, 2)
	game.ask("Welchen Aktionsmarker abgeben?", options, choose, hero, "token")


static func _contribute(game: GameController, hero: HeroState, allow_power := false) -> void:
	if allow_power:
		var targets := []
		if not _threats(game, true).is_empty():
			targets.append({"label":"Bedrohung", "value":"", "picture":ChoiceSpots.THREAT})
		for symbol in Sym.ACTIONS:
			if game.gauntlet.needs(symbol):
				targets.append({"label":"Power-up · "+Sym.label(symbol), "value":symbol})
		if targets.any(func(o): return o.value != ""):
			game.ask("Sanctum Sanctorum · Wohin mit dem Marker?", targets, func(sym: String):
				if sym.is_empty():
					_contribute(game, hero)
				else:
					game.gauntlet.contribute(game, sym))
			return
	var pick_location := func(i: int):
		var loc: LocationState = game.locations[i]
		var options := []
		for s in Sym.ACTIONS:
			if loc.threat.needs(s):
				options.append({"label":Sym.label(s),"value":s})
		var choose := func(s: String):
			if loc.threat.contribute(s):
				game._threat_cleared(loc)
			else:
				game.log_msg("  %s auf %s (%s)." % [Sym.label(s), loc.threat.name, loc.threat.progress_text()])
		game.ask("Welchen passenden Marker platzieren?", options, choose, hero, "token")
	game.ask("Auf welche Bedrohung?", _threats(game, true), pick_location, hero, "location", ChoiceSpots.help("+1 Marker"))


static func execute(game: GameController, p: Dictionary, ctx: Dictionary, op: String) -> void:
	var hero: HeroState = ctx.hero
	var here: int = ctx.location
	if not available(game, game.locations[here], hero, p):
		return
	match op:
		"gather_heroes":
			_gather(game, hero, here)
		"cycle_hand":
			_cycle(game, hero, 0)
		"draw_if_low":
			hero.draw_cards(1)
		"add_people":
			game.ask("An welchem Ort Marker hinzufügen?", _places(game, -1, true), func(i: int): _add_people(game, hero, i, int(p.amount)), hero, "location",
				ChoiceSpots.help("Bis zu %d Marker hierher" % int(p.amount)))
		"location_move_other":
			var pick := func(other: HeroState):
				var options := []
				for i in game.neighbors(other.location):
					options.append({"label":game.locations[i].name,"value":i})
				game.ask("Wohin bewegen?", options, func(i: int): game.move_hero(other, i), hero, "location")
			game.ask("Welchen anderen Helden bewegen?", _other_heroes(game, hero), pick, hero, "hero", ChoiceSpots.move())
		"move_group":
			var group: Array = game.heroes_at(here).filter(func(h): return not h.ko)
			var move := func(i: int):
				for h in group:
					game.move_hero(h, i)
			game.ask("Wohin alle Helden bewegen?", _places(game, here), move, hero, "location")
		"location_attack":
			HeroEffects._attack(game, hero, here, 1)
		"bridge_rescue":
			var add := func(i: int):
				game.place_token(i, Sym.CIVILIAN)
				game._add_steps([game.rescue_civilian.bind(here)])
			game.ask("Wo einen Zivilisten hinzufügen?", _places(game, -1, true), add, hero, "location", ChoiceSpots.help("+1 Zivilist"))
		"trade_token_draw", "trade_token_two":
			_trade(game, hero, op == "trade_token_draw", p.get("pay", Sym.ALL))
		"pay_interrogate":
			var options := []
			if not hero.hand.is_empty():
				options.append({"label":"Handkarte unter das Deck legen", "value":"card"})
			for s in Sym.ALL:
				if int(hero.tokens.get(s, 0)) > 0:
					options.append({"label":"%s-Marker abgeben" % Sym.label(s), "value":s})
			options.append({"label":"Nicht nutzen", "value":""})
			var peek := func() -> void: game.queue_effects([{"op":"interrogate"}], ctx)
			var pay := func(how: String):
				if how == "card":
					_pay_cards(game, hero, 1, peek, false)
				elif not how.is_empty():
					hero.tokens[how] -= 1
					game.log_msg("  %s gibt einen %s-Marker ab." % [hero.name, Sym.label(how)])
					peek.call()
			game.ask("Excalibur Lighthouse · Wie bezahlst du?", options, pay, hero, "option")
		"discard_for_tokens":
			var tokens: Dictionary = p.get("tokens", {})
			_pay_cards(game, hero, 1, func() -> void:
				for s in tokens:
					_gain(game, hero, s, int(tokens[s])))
		"draw_then_discard":
			if hero.draw_cards(1) > 0:
				game.log_msg("  %s zieht 1 Karte." % hero.name)
			_must_discard(game, hero, game.locations[here].name)
		"mojo_show":
			if _performed(game, here) >= int(p.get("needed", 3)):
				_gain(game, hero, Sym.WILD)
			else:
				_must_discard(game, hero, game.locations[here].name)
		"discard_for_delay":
			_pay_cards(game, hero, int(p.get("amount", 2)), func() -> void:
				game.villain_delay += 1
				game.log_msg("  Der nächste Schurkenzug wird um 1 Karte verzögert."))
		"discard_defeat_henchman":
			_pay_cards(game, hero, 1, func() -> void:
				var defeat := func(i: Variant) -> void:
					if i is ThreatCard:
						game.riders.defeat(game, i, false)
						return
					var loc: LocationState = game.locations[i]
					loc.threat.cleared = true
					game.crisis_tokens.erase(loc.threat)
					game.log_msg("  %s ist besiegt (zählt nicht als beseitigte Bedrohung)." % loc.threat.name)
					game.cue({"kind":"notice", "title":loc.threat.name, "message":"Besiegt in " + loc.name})
				game.ask("Welchen Schergen besiegen?", _henchmen(game), defeat, hero, "location", ChoiceSpots.harm("Sofort besiegen")))
		"free_threat_token":
			if p.get("discard", false):
				var discard := func(i: int):
					_discard(game, hero, i)
					_contribute(game, hero)
				game.ask("Welche Handkarte ablegen?", _hand_options(hero), discard, hero, "hand")
			else:
				_contribute(game, hero, true)
		"sacrifice_for_threat":
			var choose_hero := func(other: HeroState):
				var clear := func(i: Variant):
					while not other.hand.is_empty():
						_discard(game, other, 0)
					if i is ThreatCard:
						game.riders.defeat(game, i)
					else:
						var loc: LocationState = game.locations[i]
						loc.threat.cleared = true
						game._threat_cleared(loc)
					game._knock_out(other)
				game.ask("Welche Bedrohung sofort beseitigen?", _threats(game), clear, hero, "location", ChoiceSpots.help("Sofort beseitigen"))
			game.ask("Welchen anderen Helden K.O. setzen?", _other_heroes(game, hero, true), choose_hero, hero, "hero", ChoiceSpots.harm())
		"discard_for_attack":
			var discard := func(i: int):
				if i >= 0:
					_discard(game, hero, i)
					_gain(game, hero, Sym.ATTACK, int(p.amount))
			game.ask("Handkarte für Angriffsmarker ablegen?", _hand_options(hero, true), discard, hero, "option")
		"wild_per_hero":
			_gain(game, hero, Sym.WILD, _other_heroes(game, hero, true).size())
		"move_thanos":
			game.villain.location = here
			game.log_msg("  %s bewegt sich nach %s." % [game.villain.name, game.locations[here].name])
			var loc: LocationState = game.locations[here]
			if loc.has_active_threat() and loc.threat.trigger == "villain_arrives":
				game._add_steps([game._trigger_threat.bind(loc)])
		"gain_token_choice":
			var options := []
			for symbol in p.get("symbols", Sym.ACTIONS):
				options.append({"label":Sym.label(symbol), "value":symbol})
			game.ask("Welchen Aktionsmarker erhalten?", options, func(symbol: String): _gain(game, hero, symbol), hero, "token")
		"strike_anywhere":
			var hit := func(target: Dictionary):
				HeroEffects._hit(game, int(target.location), str(target.kind), 1)
			game.ask("Wem 1 Schaden zufügen?", _strike_targets(game), hit, hero, "option")
		"civilian_strike":
			var strike := func(target: Dictionary):
				HeroEffects._hit(game, int(target.location), str(target.kind), 1)
			game.ask("Cape Citadel · Wem 1 Schaden zufügen?", _nearby_strikes(game, here), strike, hero, "option")
		"must_discard_card":
			_must_discard(game, hero, game.locations[here].name)
		"discard_token":
			var options := []
			for symbol in Sym.ALL:
				if int(hero.tokens.get(symbol, 0)) > 0:
					options.append({"label":Sym.label(symbol) + "-Marker", "value":symbol})
			game.ask("%s · Welchen Aktionsmarker abgeben?" % game.locations[here].name, options, func(symbol: String) -> void:
				hero.tokens[symbol] -= 1
				game.log_msg("  %s gibt 1 %s-Marker ab." % [hero.name, Sym.label(symbol)]), hero, "token")
		"exchange_tokens":
			game.ask("Mit wem Aktionsmarker tauschen?", _other_heroes(game, hero, true) + [{"label":"Nicht tauschen", "value":null}],
				func(other: Variant) -> void:
					if other is HeroState:
						_exchange(game, hero, other), hero, "hero")
		"school_support":
			game.ask("Welcher Held erhält Unterstützung?", _other_heroes(game, hero, true), func(other: HeroState): _support(game, hero, other), hero, "hero")
		"nearby_other_draw":
			var draw := func(other: HeroState):
				other.draw_cards(1)
				game.log_msg("  %s zieht 1 Karte." % other.name)
			game.ask("Welcher Held zieht 1 Karte?", _nearby_drawers(game, hero, here), draw, hero, "hero")
		"swap_two_story_cards":
			var owner: HeroState = hero if p.get("own", false) else null
			var first := func(i: int):
				var second := func(j: int):
					var old: Dictionary = game.storyline[i]
					game.storyline[i] = game.storyline[j]
					game.storyline[j] = old
					game.log_msg("  Zwei Heldenkarten in der Storyline wurden vertauscht.")
				game.ask("Zweite Heldenkarte wählen", _story_options(game, i, owner), second, hero, "storyline")
			game.ask("Erste Heldenkarte wählen", _story_options(game, -1, owner), first, hero, "storyline")
