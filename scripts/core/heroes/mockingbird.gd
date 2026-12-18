extends RefCounted
## Mockingbird: special abilities (effect ops in data/heroes/mockingbird.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("spymaster", _spymaster, true)


static func _spymaster(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.next_spawn_guard = ctx.hero
	game.log_msg("  Spymaster schützt den Ort beim nächsten Masterplan.")
