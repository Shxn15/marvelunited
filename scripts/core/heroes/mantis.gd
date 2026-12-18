extends RefCounted
## Mantis: special abilities (effect ops in data/heroes/mantis.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("astral_projection", _astral_projection, true)
	library.register("empathic_manipulation", _empathic_manipulation, true)


static func _astral_projection(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["astral_projection"] = true


static func _empathic_manipulation(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.next_bam_cancel = true
