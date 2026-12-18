extends RefCounted
## Okoye: special abilities (effect ops in data/heroes/okoye.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("dora_milaje", _dora_milaje, true)
	library.register_guard("dora_milaje", "cover", 10, _cover, _offer_cover)
	library.register("peek_own_deck", _peek_own_deck)


static func _dora_milaje(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.guards["dora_milaje"] = true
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


static func _guards_for(game: GameController, h: HeroState) -> Array:
	return game.heroes.filter(func(other): return other != h and other.has_guard("dora_milaje") and not other.ko and not other.eliminated and other.location == h.location)


## Dora Milaje: another hero here may take the damage instead (asked as a step).
static func _cover(game: GameController, h: HeroState, amount: int) -> bool:
	if _guards_for(game, h).is_empty():
		return false
	game._add_steps([game._guard_step.bind(h, amount, "dora_milaje")])
	return true


static func _offer_cover(game: GameController, h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable:
		return
	var guards := _guards_for(game, h)
	if guards.is_empty():
		HeroDamage._apply_hero_damage(game, h, amount)
		return
	var options := [{"label":h.name + " erleidet den Schaden", "value":h}]
	for guard in guards:
		options.append({"label":guard.name + " übernimmt den Schaden", "value":guard})
	var choose := func(recipient: HeroState):
		HeroDamage._apply_hero_damage(game, recipient, amount)
	game.ask("Dora Milaje · Schaden übernehmen?", options, choose, guards[0], "option")
