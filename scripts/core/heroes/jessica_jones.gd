extends RefCounted
## Jessica Jones: special abilities (effect ops in data/heroes/jessica_jones.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("expert_detective", _expert_detective)
	library.register("private_investigator", _private_investigator)


static func _expert_detective(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var card := HeroEffects._reveal_top_plan(game, "Expert Detective")
	if card != null and card.movement != "stone":
		var hero: HeroState = ctx.hero
		hero.tokens[Sym.WILD] += maxi(0, card.move)


static func _private_investigator(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	HeroEffects._reveal_top_plan(game, "Private Investigator")
	var hero: HeroState = ctx.hero
	var options := HeroEffects._destinations(game, hero)
	options.append({"label":"Hier bleiben","value":hero.location})
	game.ask("Private Investigator · Zielort", options, func(i: int): game.move_hero(hero, i), hero, "location")
