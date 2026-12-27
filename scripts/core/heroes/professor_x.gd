extends RefCounted
## Professor X: special abilities (effect ops in data/heroes/professor_x.json).
## Genius Intelligence uses the shared treat_as_wild op (hero_shared_ops.gd).


static func register_into(library: EffectLibrary) -> void:
	library.register("mind_alteration", _mind_alteration)
	library.register("give_other_tokens", _give_other_tokens)
	library.register("telepathic_swap", _telepathic_swap)


## Up to `amount` thugs at his location become civilians.
static func _mind_alteration(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var most := mini(int(p.get("amount", 2)), loc.count(Sym.THUG))
	if most <= 0:
		return
	var options := []
	for n in range(most, -1, -1):
		options.append({"label":"%d Handlanger verwandeln" % n, "value":n})
	var turn := func(n: int) -> void:
		for i in loc.tokens.size():
			if n > 0 and loc.matches(i, Sym.THUG):
				loc.tokens[i] = Sym.CIVILIAN
				n -= 1
		loc.convert_civilians()
		game.log_msg("  Mind Alteration · Handlanger in %s werden zu Zivilisten." % loc.name)
	game.ask("Mind Alteration", options, turn, hero, "option")


## Leadership: action tokens from the pool to another hero.
static func _give_other_tokens(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var tokens: Dictionary = p.get("tokens", {})
	var give := func(h: HeroState) -> void:
		for k in tokens:
			h.tokens[k] = int(h.tokens.get(k, 0)) + int(tokens[k])
		game.log_msg("  %s erhält Aktionsmarker: %s" % [h.name, Sym.dict_text(tokens)])
	game.ask("Leadership · Wer erhält %s?" % Sym.dict_text(tokens), HeroEffects._other_options(game, ctx.hero), give, ctx.hero, "hero")


## Telepathy: another hero swaps any number of hand cards with own storyline cards.
static func _telepathic_swap(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var pick := func(h: HeroState) -> void:
		_swap(game, ctx.hero, h, [], [])
	game.ask("Telepathy · Welcher Held tauscht?", HeroEffects._other_options(game, ctx.hero), pick, ctx.hero, "hero")


static func _swap(game: GameController, xavier: HeroState, hero: HeroState, used_story: Array, used_hand: Array) -> void:
	var stories := [{"label":"Fertig","value":-1}]
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if i not in used_story and entry.get("hero") == hero and not entry.get("facedown", false):
			stories.append({"label":"#%d · %s" % [i + 1, entry.card.name], "value":i, "card":entry.card})
	var hands := [{"label":"Fertig","value":-1}]
	for i in hero.hand.size():
		if i not in used_hand:
			hands.append({"label":hero.hand[i].name + " · " + Sym.list_text(hero.hand[i].symbols), "value":i, "card":hero.hand[i]})
	if stories.size() <= 1 or hands.size() <= 1:
		return
	var choose_story := func(story_index: int) -> void:
		if story_index < 0:
			return
		var choose_hand := func(hand_index: int) -> void:
			if hand_index < 0:
				return
			var before: Array = HeroEffects._shared_symbols(game)
			var entry: Dictionary = game.storyline[story_index]
			var old: HeroCard = entry.card
			entry.card = hero.hand[hand_index]
			hero.hand[hand_index] = old
			var after: Array = HeroEffects._shared_symbols(game)
			if game.turn.has("pool"):
				for symbol in Sym.ALL:
					game.turn.pool[symbol] = maxi(0, int(game.turn.pool.get(symbol, 0)) + after.count(symbol) - before.count(symbol))
			game.log_msg("  Telepathy · %s tauscht eine Handkarte mit der Storyline." % hero.name)
			used_story.append(story_index)
			used_hand.append(hand_index)
			_swap(game, xavier, hero, used_story, used_hand)
		game.ask("Telepathy · Handkarte von %s" % hero.name, hands, choose_hand, xavier, "option")
	game.ask("Telepathy · Storyline-Karte von %s" % hero.name, stories, choose_story, xavier, "option")
