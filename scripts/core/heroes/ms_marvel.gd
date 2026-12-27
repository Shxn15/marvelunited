extends RefCounted
## Ms. Marvel: special abilities (effect ops in data/heroes/ms_marvel.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("elongation", _elongation, true)
	library.register("appearance_alteration", _appearance_alteration, true)
	library.register("morphogenetics", _morphogenetics)


static func _elongation(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["elongation"] = true


static func _appearance_alteration(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	for symbol in Sym.ACTIONS:
		game.turn.pool[Sym.WILD] += int(game.turn.pool.get(symbol, 0))
		game.turn.pool[symbol] = 0


static func _morphogenetics(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_morph_swap(game, ctx.hero, [], [])


static func _morph_swap(game: GameController, hero: HeroState, used_story: Array, used_hand: Array) -> void:
	var stories := [{"label":"Fertig","value":-1}]
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if i not in used_story and entry.get("hero") == hero and not entry.get("facedown", false):
			stories.append({"label":"#%d · %s" % [i+1,entry.card.name],"value":i,"card":entry.card})
	var hands := [{"label":"Fertig","value":-1}]
	for i in hero.hand.size():
		if i not in used_hand:
			hands.append({"label":hero.hand[i].name + " · " + Sym.list_text(hero.hand[i].symbols),"value":i,"card_index":i,"card":hero.hand[i]})
	if stories.size() <= 1 or hands.size() <= 1:
		return
	var choose_story := func(story_index: int):
		if story_index < 0:
			return
		var choose_hand := func(hand_index: int):
			if hand_index < 0:
				return
			var before: Array = HeroEffects._shared_symbols(game)
			var entry: Dictionary = game.storyline[story_index]
			var old: HeroCard = entry.card
			entry.card = hero.hand[hand_index]
			hero.hand[hand_index] = old
			if is_same(entry, game.turn.get("entry", {})):
				game.turn.card = entry.card
			var after: Array = HeroEffects._shared_symbols(game)
			for symbol in Sym.ALL:
				game.turn.pool[symbol] = maxi(0, int(game.turn.pool.get(symbol, 0)) + after.count(symbol) - before.count(symbol))
			used_story.append(story_index)
			used_hand.append(hand_index)
			_morph_swap(game, hero, used_story, used_hand)
		game.ask("Morphogenetics · Handkarte wählen", hands, choose_hand, hero, "option")
	game.ask("Morphogenetics · Storyline-Karte wählen", stories, choose_story, hero, "option")
