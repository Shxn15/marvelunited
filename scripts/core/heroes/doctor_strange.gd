extends RefCounted
## Doctor Strange: special abilities (effect ops in data/heroes/doctor_strange.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("book_vishanti", _book_vishanti)
	library.register("cloak_levitation", _cloak_levitation)
	library.register("eye_agamotto", _eye_agamotto)
	library.register("orb_agamotto", _orb_agamotto, true)


static func _shuffle_plans(game: GameController) -> void:
	var slots: Array = []
	var cards: Array = []
	for i in game.villain.deck.size():
		if not game.gauntlet.marker(game.villain.deck.cards[i]):
			slots.append(i)
			cards.append(game.villain.deck.cards[i])
	var shuffled := Deck.new(cards)
	shuffled.shuffle(game.rng)
	for i in slots.size():
		game.villain.deck.cards[slots[i]] = shuffled.cards[i]


static func _book_vishanti(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Nicht entfernen","value":-1}]
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if not game.gauntlet.marker(card):
			options.append({"label":card.describe(),"value":i,"art":card.art})
	var choose := func(index: int):
		if index < 0:
			return
		# Retain fixed marker slots by shifting real plans through real slots.
		var card: MasterPlanCard = game.villain.deck.cards[index]
		var last := index
		for i in range(index+1, game.villain.deck.size()):
			if not game.gauntlet.marker(game.villain.deck.cards[i]):
				game.villain.deck.cards[last] = game.villain.deck.cards[i]
				last = i
		game.villain.deck.cards.remove_at(last)
		_shuffle_plans(game)
		game.log_msg("  Book of Vishanti entfernt " + card.name + ".")
	game.ask("Book of Vishanti · Masterplan entfernen", options, choose, ctx.hero, "option")


static func _cloak_levitation(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := [{"label":"Eine Bewegung","value":false}]
	for i in game.neighbors(hero.location):
		if not HeroEffects._targets(game, i, 1).is_empty() or HeroEffects.can_redirect_attack(game, hero):
			options.append({"label":"Ein Angriff am Nachbarort","value":true})
			break
	var choose := func(attack: bool):
		if attack:
			HeroEffects._remote_attack(game, {"amount":1,"title":"Cloak of Levitation"}, ctx)
		else:
			HeroEffects._one_move(game, hero)
	game.ask("Cloak of Levitation", options, choose, hero, "option")


static func _eye_agamotto(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := [{"label":"Keine Karte zurücklegen","value":-1}]
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get("type") == "villain" and not game.gauntlet.marker(entry.card):
			var card: MasterPlanCard = entry.card
			options.append({"label":"#%d · %s" % [i+1,"Verdeckter Masterplan" if entry.get("facedown",false) else card.name],"value":i})
	var choose := func(index: int):
		if index < 0:
			return
		var entry: Dictionary = game.storyline.pop_at(index)
		game.villain.behaviour.plan_returned(game, entry)
		game.villain.deck.put_bottom(entry.card)
		_shuffle_plans(game)
	game.ask("Eye of Agamotto · Masterplan aus der Storyline wählen", options, choose, ctx.hero, "storyline")


static func _orb_agamotto(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Orb of Agamotto deckt den obersten Masterplan auf, solange diese Karte offen ausliegt.")
