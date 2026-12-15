extends RefCounted
## Miles Morales: special abilities (effect ops in data/heroes/miles_morales.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("delay_villain", _delay_villain)


static func _delay_villain(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if game.villain.in_play and hero.location == game.villain.location:
		game.villain_delay += 1
		game.log_msg("  Der nächste Schurkenzug wird um eine Heldenkarte verzögert.")
