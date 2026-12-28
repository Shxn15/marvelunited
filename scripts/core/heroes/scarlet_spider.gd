extends RefCounted
## Scarlet Spider: Spider-Sense (effect op in data/heroes/scarlet_spider.json). While the card lies
## face up his wild tokens stop damage, one each. The other cards use shared ops.


static func register_into(library: EffectLibrary) -> void:
	library.register("wild_shield", _gain, true)
	library.register_guard("wild_shield", "dodge", 85, _shield)


static func _gain(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.tokens[Sym.WILD] += 1
	g.log_msg("  Spider-Sense · 1 Joker-Marker. Joker-Marker halten Schaden ab, solange die Karte offen liegt.")


static func _shield(g: GameController, h: HeroState, amount: int) -> bool:
	var most := mini(amount, int(h.tokens[Sym.WILD]))
	if most <= 0 or g.ongoing(h, "wild_shield").is_empty():
		return false
	var options := []
	for n in range(most, -1, -1):
		options.append({"label":"Keinen Marker" if n == 0 else "%d Joker-Marker" % n, "value":n, "picture":Sym.WILD})
	var pay := func(n: int) -> void:
		h.tokens[Sym.WILD] -= n
		if n > 0:
			g.log_msg("  Spider-Sense · %s ignoriert %d Schaden." % [h.name, n])
		HeroDamage.reduced(g, h, amount - n, "wild_shield")
	g.ask("Spider-Sense · Wie viel von %d Schaden ignorieren?" % amount, options, pay, h, "option")
	return true
