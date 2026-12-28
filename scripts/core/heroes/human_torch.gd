extends RefCounted
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("pyrogenesis", HeroEffects.SharedOps.ongoing, true)
	library.register_action("ignite", _offers, _ignite, "In Angriff umwandeln")
	library.register("nova_flame", _nova)


static func _offers(g: GameController) -> Array:
	if g.remaining(Sym.HEROIC) > 0 and not HeroActions.barred(g, Sym.ATTACK) and not g.ongoing(g.active_hero(), "pyrogenesis").is_empty():
		return [{"kind":"ignite", "symbol":Sym.HEROIC, "label":"Pyrogenesis · 1 Heldentat als Angriff verwenden"}]
	return []


static func _ignite(g: GameController, _action: Dictionary) -> void:
	if not _offers(g).is_empty():
		g.ActionRules.pay(g.turn, g.active_hero().tokens, Sym.HEROIC, false, true)
		g.turn.pool[Sym.ATTACK] += 1
		g.log_msg("  Pyrogenesis · 1 Heldentat wird zum Angriff.")


static func _nova(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var pay := func(i: int) -> void:
		var paid: HeroCard = h.hand.pop_at(i)
		h.deck.put_bottom(paid)
		g.villain.behaviour.on_card_discarded(g, paid)
		var loc: LocationState = g.locations[h.location]
		var steps := []
		for target: Dictionary in HeroEffects._targets(g, loc.index, 2):
			var count := loc.count(Sym.THUG) if target.value == "thug" else 1
			for n in count:
				steps.append(HeroEffects._hit.bind(g, loc.index, target.value, 2))
		for other: HeroState in g.heroes_at(h.location):
			if other != h and not other.ko:
				steps.append(g.damage_hero.bind(other, 2))
		steps.append(Kit.discard_civilians.bind(g, loc, -1))
		g._add_steps(steps)
	LocationEffects._choose_hand(g, h, "Nova Flame · 1 Handkarte unter dein Deck", pay)
