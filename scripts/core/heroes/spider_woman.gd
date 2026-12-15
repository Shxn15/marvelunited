extends RefCounted
## Spider-Woman: special abilities (effect ops in data/heroes/spider_woman.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("poison_blast", _poison_blast)


static func _poison_blast(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var choose := func(delay: bool):
		if delay:
			game.villain_delay += 1
			game.log_msg("  Der nächste Schurkenzug wird um eine Heldenkarte verzögert.")
		else:
			HeroEffects._bonus_actions(game, {"tokens":{Sym.ATTACK:2}}, ctx)
	game.ask("Poison Blast", [{"label":"Zwei zusätzliche Angriffe","value":false},{"label":"Schurkenzug verzögern","value":true}], choose, ctx.hero, "option")
