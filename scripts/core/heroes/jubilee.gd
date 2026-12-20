extends RefCounted
## Jubilee: special abilities (effect ops in data/heroes/jubilee.json).
## Psionic Shields lasts until the next villain BAM! that would affect her
## (GameState.bam_shields; VillainRules.bam_shielded spares her damage and crises).

const Rules := preload("res://scripts/core/villain_rules.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("explosive_light_blasts", _explosive_light_blasts)
	library.register("psionic_shields", _psionic_shields, true)
	library.register_guard("psionic_shields", "dodge", 1, _shield)


## One attack against each of up to `targets` different enemies at her location.
static func _explosive_light_blasts(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	_blast(game, ctx.hero, int(p.get("targets", 3)), [])


static func _blast(game: GameController, hero: HeroState, left: int, hit: Array) -> void:
	if left <= 0 or game.game_over:
		return
	# Each thug token is its own target; henchman and villain once each.
	var options: Array = HeroEffects._targets(game, hero.location, 1).filter(func(o: Dictionary) -> bool: return o.value == "thug" or o.value not in hit)
	if options.is_empty():
		return
	if not hit.is_empty():
		options.append({"label":"Fertig", "value":""})
	var fire := func(kind: String) -> void:
		if kind.is_empty():
			return
		HeroEffects._hit(game, hero.location, kind, 1)
		hit.append(kind)
		game._add_steps([_blast.bind(game, hero, left - 1, hit)])
	game.ask("Explosive Light Blasts · Ziel %d von 3" % (hit.size() + 1), options, fire, hero, "option")


static func _psionic_shields(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if hero not in game.bam_shields:
		game.bam_shields.append(hero)
	game.log_msg("  Psionic Shields · %s ignoriert das nächste BAM!, das sie trifft." % hero.name)


static func _shield(game: GameController, h: HeroState, _amount: int) -> bool:
	return Rules.bam_shielded(game, h)
