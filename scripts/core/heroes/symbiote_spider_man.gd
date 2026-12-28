extends RefCounted
## Symbiote Spider-Man: Symbiote Enhancement (effect op in data/heroes/symbiote_spider_man.json) costs
## the choice of the next card. His other cards use shared ops.


static func register_into(library: EffectLibrary) -> void:
	library.register("random_next", _random_next)


static func _random_next(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.random_next = true
	g.log_msg("  %s spielt die nächste Karte zufällig." % ctx.hero.name)
