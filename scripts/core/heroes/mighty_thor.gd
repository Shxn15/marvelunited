extends RefCounted
## Mighty Thor: special abilities (effect ops in data/heroes/mighty_thor.json). Her Mjolnir cards and
## Teleportation are shared ops, the equipment lives in Equipment.


static func register_into(library: EffectLibrary) -> void:
	library.register("energy_redirection", _redirect)


## HeroDamage.sheltered reads the list; it is gone at the start of her next turn.
static func _redirect(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var here := g.heroes_at(h.location).filter(func(o: HeroState) -> bool: return not o.ko)
	h.guards[HeroDamage.SHELTERS] = here
	g.log_msg("  Energy Redirection · Kein Schaden für %s." % ", ".join(here.map(func(o: HeroState) -> String: return o.name)))
