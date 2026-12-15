extends RefCounted
## Okoye: special abilities (effect ops in data/heroes/okoye.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("dora_milaje", _dora_milaje)
	library.register("peek_own_deck", _peek_own_deck)


static func _dora_milaje(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.bodyguard = true
	game.log_msg("  Dora Milaje ist bis zum nächsten Zug aktiv.")


static func _peek_own_deck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if hero.deck.cards.is_empty():
		return
	var card: HeroCard = hero.deck.cards[0]
	var choose := func(bottom: bool):
		if bottom and not hero.deck.cards.is_empty() and hero.deck.cards[0] == card:
			hero.deck.put_bottom(hero.deck.draw())
	game.ask("Accomplished Strategist · " + card.name, [{"label":"Oben lassen","value":false,"art":card.art},{"label":"Unter das Deck legen","value":true,"art":card.art}], choose, hero, "option")
