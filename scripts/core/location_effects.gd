class_name LocationEffects
extends RefCounted

const Geddon := preload("res://scripts/core/spider_geddon_locations.gd")
const Multiverse := preload("res://scripts/core/multiverse_locations.gd")
const Expansion := preload("res://scripts/core/expansion_location_effects.gd")
## Optionale Ortsaktionen. Der Controller wartet auf jede Entscheidung,
## auch auf den zweiten Marker im Central Park.


static func register_into(library: EffectLibrary) -> void:
	library.register("draw_to", _draw_to)
	library.register("search_deck", _search_deck)
	library.register("swap_storyline", _swap_storyline)
	library.register("discard_for_crisis", _discard_for_crisis)
	library.register("relocate_tokens", _relocate_tokens)
	library.register("discard_thug", _discard_thug)
	library.register("add_crisis", _add_crisis)
	preload("res://scripts/core/fantastic_locations.gd").register_into(library)
	Expansion.register_into(library)
	Geddon.register_into(library)
	Multiverse.register_into(library)


static func available(game: GameController, loc: LocationState, hero: HeroState) -> bool:
	if loc.exchange_after > 0 or not loc.end_of_turn_available():
		return false
	if loc.end_of_turn_effects.size() != 1:
		return true
	var effect: Dictionary = loc.end_of_turn_effects.front()
	if game.villain.protected_plan_deck and effect.op in EffectLibrary.PLAN_OPS:
		return false
	if effect.get("alone", false):
		return loc.tokens.is_empty() and game.heroes_at(loc.index).size() == 1 and not game.villain_at(loc.index) \
			and not game.crisis_tokens.has(loc) and not game.challenges.press.has(loc) and not game.chaos.at(game, loc.index) \
			and loc.plan_number == 0 and not hero.deck.is_empty()
	match effect.get("op", ""):
		"draw_to":
			return hero.hand.size() < int(effect.amount) and not hero.deck.is_empty()
		"search_deck":
			return not hero.deck.is_empty()
		"swap_storyline":
			return hero.hand.size() > (1 if effect.get("discard", false) else 0) and not _own_cards(game, hero).is_empty()
		"discard_for_crisis":
			return not hero.hand.is_empty() and not _crisis_targets(game).is_empty()
		"relocate_tokens":
			return not loc.tokens.is_empty() and not _destinations(game, loc).is_empty()
		"discard_thug":
			return game.locations.any(func(l): return l.count(Sym.THUG) > 0)
		"rescue_civilians":
			if effect.get("where", "here") == "here":
				return loc.count(Sym.CIVILIAN) > 0
		"interrogate":
			return game._has_normal_plans()
	if effect.get("op", "") in Expansion.OPS:
		return Expansion.available(game, loc, hero, effect)
	return Geddon.available(game, loc, hero, effect) and Multiverse.available(game, loc, hero, effect)


static func _draw_to(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var drawn := hero.draw_cards(maxi(0, int(params.amount) - hero.hand.size()))
	game.log_msg("  %s zieht %d Karte(n)." % [hero.name, drawn])


static func _card_option(card: HeroCard, index: int) -> Dictionary:
	var label := Sym.list_text(card.symbols)
	if card.has_special():
		label = "%s · %s" % [card.name, label]
	return {"value": index, "label": label, "details": card.describe(), "card": card}


static func _choose_hand(game: GameController, hero: HeroState, prompt: String, on_pick: Callable, context := {}) -> void:
	var options := []
	for i in hero.hand.size():
		var option := _card_option(hero.hand[i], i)
		option.card_index = i
		options.append(option)
	game.ask(prompt, options, on_pick, hero, "hand", context)


static func _search_deck(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for i in hero.deck.size():
		options.append(_card_option(hero.deck.cards[i], i))
	var select := func(i: int):
		var chosen: HeroCard = hero.deck.cards.pop_at(i)
		hero.deck.shuffle(game.rng)
		hero.deck.cards.push_front(chosen)
		game.log_msg("  %s legt „%s“ auf das gemischte Deck." % [hero.name, chosen.name])
	game.ask("Welche Karte soll ganz oben liegen?", options, select, hero, "deck")


static func _own_cards(game: GameController, hero: HeroState) -> Array:
	var result := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get("hero") == hero and entry.type == "hero" and not entry.get("facedown", false):
			var option := _card_option(entry.card, i)
			option.label = "#%02d  %s" % [i + 1, option.label]
			result.append(option)
	return result


static func _swap_storyline(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var targets := _own_cards(game, hero)
	if targets.is_empty():
		return
	if params.get("discard", false):
		# Sentinel Space Station: a hand card goes under the deck first (optional).
		if hero.hand.size() < 2:
			return
		var options: Array = [{"label":"Nicht tauschen", "value":-1}]
		for i in hero.hand.size():
			options.append(_card_option(hero.hand[i], i))
		var pay := func(i: int):
			if i < 0:
				return
			var card: HeroCard = hero.hand.pop_at(i)
			hero.deck.put_bottom(card)
			game.villain.behaviour.on_card_discarded(game, card)
			game.log_msg("  %s legt „%s“ unter das Deck." % [hero.name, card.name])
			_swap_storyline(game, {}, ctx)
		game.ask("Welche Handkarte unter das Deck legen, um zu tauschen?", options, pay, hero, "option")
		return
	var pick_hand := func(hand_index: int):
		var swap := func(story_index: int):
			var entry: Dictionary = game.storyline[story_index]
			var old_card: HeroCard = entry.card
			entry.erase("covered")
			entry.card = hero.hand[hand_index]
			hero.hand[hand_index] = old_card
			game.log_msg("  %s tauscht „%s“ gegen „%s“." % [hero.name, entry.card.name, old_card.name])
		game.ask("Welche eigene Karte nimmst du aus der Storyline?", targets, swap, hero, "storyline", {"swap_hand": hand_index})
	_choose_hand(game, hero, "Welche Handkarte soll in die Storyline?", pick_hand, {"swap_source": true})


static func _add_crisis(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var count := int(params.get("amount", 1))
	var key := str(params.get("target", "location"))
	if key == "location":
		for i in game.effects.resolve_locations(game, params.get("where", "here"), ctx):
			game.add_crisis(game.locations[i], count)
	elif key == "villain":
		game.add_crisis(game.villain, count)
	elif ctx.has(key):
		game.add_crisis(ctx[key], count)


static func _crisis_targets(game: GameController) -> Array:
	var targets := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		var covered: Array = entry.get("covered", [])
		for symbol in Sym.ALL:
			if symbol in covered:
				var label := "#%d · %s · %s" % [i+1, entry.hero.name, Sym.label(symbol)]
				targets.append({"label":label, "value":{"entry":entry, "symbol":symbol}})
	for loc in game.locations:
		for slot in loc.marked_slots:
			targets.append({"label": "%s · %s %d" % [loc.name, Sym.label(loc.tokens[slot]), slot + 1], "value": {"loc":loc,"slot":slot}})
	for target in game.crisis_tokens:
		if target is HeroState and target.ko:
			continue
		var label := "%s  ×%d" % [target.name, game.crisis_tokens[target]]
		targets.append({"label": label, "value": target})
	return targets


static func _discard_for_crisis(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var targets := _crisis_targets(game)
	if targets.is_empty():
		return
	var pay := func(i: int):
		var remove := func(target):
			var card: HeroCard = hero.hand.pop_at(i)
			hero.deck.put_bottom(card)
			game.villain.behaviour.on_card_discarded(game, card)
			if target is Dictionary and target.has("entry"):
				var entry: Dictionary = target.entry
				entry.covered.erase(target.symbol)
				if entry.covered.is_empty():
					entry.erase("covered")
				game.log_msg("  %s ist wieder sichtbar." % Sym.label(target.symbol))
				return
			if target is Dictionary:
				target.loc.marked_slots.erase(target.slot)
				game.log_msg("  Krisenmarker von einem %s entfernt." % ("Doombot" if target.loc.tokens[target.slot] == Sym.DOOMBOT else "Zivilisten"))
				return
			game.remove_crisis(target)
			game.log_msg("  %s legt „%s“ unter das Deck und entfernt 1 Krise bei %s." % [hero.name, card.name, target.name])
		game.ask("Wo entfernst du 1 Krisenmarker?", targets, remove, hero, "crisis")
	_choose_hand(game, hero, "Welche Handkarte legst du unter dein Deck?", pay)


static func _discard_thug(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var targets := []
	for loc in game.locations:
		if loc.count(Sym.THUG) > 0:
			targets.append({"label": loc.name, "value": loc.index, "location": loc.index})
	var discard := func(i: int):
		# Das Entfernen eines Markers zählt nicht als Sieg für die Mission.
		game.locations[i].remove_token(Sym.THUG)
		game.log_msg("  1 Handlanger in %s wurde entfernt." % game.locations[i].name)
	game.ask("Wo entfernst du 1 Handlanger?", targets, discard, ctx.hero, "location", ChoiceSpots.harm("−1 Handlanger"))


static func _destinations(game: GameController, source: LocationState) -> Array:
	var result := []
	for loc in game.locations:
		if loc != source and loc.free_slots() > 0:
			result.append({"label": loc.name, "value": loc.index, "location": loc.index})
	return result


static func _relocate_tokens(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var remaining := int(params.amount)
	var origin: LocationState = game.locations[ctx.location]
	var destinations := _destinations(game, origin)
	if remaining <= 0 or destinations.is_empty() or origin.tokens.is_empty():
		return
	var options := []
	for token in [Sym.CIVILIAN, Sym.THUG, Sym.DOOMBOT]:
		if token in origin.tokens:
			var marks := origin.marked_slots.filter(func(slot: int) -> bool: return origin.tokens[slot] == token)
			if not marks.is_empty():
				if token == Sym.CIVILIAN:
					options.append({"label":"Markierten Zivilisten verschieben","value":"marked"})
				else:
					options.append({"label":"Gepanzerten Doombot verschieben","value":"marked_bot","picture":token})
				if marks.size() == origin.tokens.count(token):
					continue
			options.append({"label": "%s verschieben" % Sym.label(token), "value": token})
	options.append({"label": "Fertig", "value": ""})
	var choose_token := func(token: String):
		if token.is_empty():
			return
		var marked := token in ["marked", "marked_bot"]
		var person := token if not marked else Sym.CIVILIAN if token == "marked" else Sym.DOOMBOT
		var slot := origin.tokens.find(person)
		if marked:
			slot = origin.marked_slots.filter(func(s: int) -> bool: return origin.tokens[s] == person).front()
		else:
			while slot >= 0 and slot in origin.marked_slots:
				slot = origin.tokens.find(person, slot + 1)
		var transfer := func(i: int):
			var dest: LocationState = game.locations[i]
			if dest.free_slots() > 0 and origin.remove_token(person, slot):
				dest.add_token(person)
				if marked:
					dest.marked_slots.append(dest.tokens.size() - 1)
				game.log_msg("  %s von %s nach %s verschoben." % [Sym.label(person), origin.name, dest.name])
				_relocate_tokens(game, {"amount": remaining - 1}, ctx)
		game.ask("Wohin mit dem Marker?", destinations, transfer, ctx.hero, "location")
	game.ask("Marker verschieben · noch %d möglich" % remaining, options, choose_token, ctx.hero, "token")
