extends RefCounted
## Cable (X-Force): special abilities (effect ops in data/heroes/cable.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("psychic_mastery", _psychic_mastery)
	library.register("technoactive_manipulation", _technoactive_manipulation)


## Psychic Mastery: every hero draws 1 card, then every hero puts 1 hand card under the deck.
static func _psychic_mastery(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var team: Array = game.heroes.filter(func(h: HeroState) -> bool: return not h.eliminated and not h.ko)
	var steps := []
	for h: HeroState in team:
		if h.draw_cards(1) > 0:
			game.log_msg("  Psychic Mastery · %s zieht 1 Karte." % h.name)
	for h: HeroState in team:
		steps.append(_discard_one.bind(game, h))
	game._add_steps(steps)


static func _discard_one(game: GameController, h: HeroState) -> void:
	if h.hand.is_empty():
		return
	var options := []
	for i in h.hand.size():
		options.append({"label":h.hand[i].name + " · " + Sym.list_text(h.hand[i].symbols), "value":i, "card_index":i})
	game.ask("Psychic Mastery · %s legt 1 Handkarte unter das Deck" % h.name, options, func(i: int) -> void: game._discard_card(i, h), h, "option")


## Technoactive Manipulation: a hand card under the deck pays for extra actions this turn.
static func _technoactive_manipulation(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if hero.hand.is_empty():
		game.log_msg("  Technoactive Manipulation · keine Handkarte zum Ablegen.")
		return
	var tokens: Dictionary = p.get("tokens", {Sym.WILD: 2})
	LocationEffects.Expansion._pay_cards(game, hero, 1, func() -> void:
		HeroEffects._bonus_actions(game, {"tokens": tokens}, ctx))
