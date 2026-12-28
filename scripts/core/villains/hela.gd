extends VillainBehaviour
## Hela starts on her dashboard and enters at the location of the hero with the most
## cards in hand. While she is away, a K.O. or BAM! brings her in.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")

const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.villain.in_play = false


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	if g.heroes.all(func(hero: HeroState) -> bool: return hero.knocked_out()):
		g._lose("Alle Helden sind gleichzeitig K.O.")
		return true
	if not g.villain.in_play:
		g._add_steps([enter.bind(g)])
		return true
	return false


func bam_while_absent(g: GameController) -> bool:
	enter(g)
	return true


func has_hud_counter() -> bool:
	return true


func enter(g: GameController) -> void:
	Rules.most_cards(g, func(index: int) -> void:
		g.villain.in_play = true
		g.villain.location = index
		g.log_msg("  Hela betritt " + g.locations[index].name + ".")
		g._add_steps([g.trigger_bam.bind(false)]))


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("hela_overflow", _op_hela_overflow)
	library.register("necro_hit", _op_necro_hit)
	library.register("revive_fenris", _op_revive_fenris)


static func _op_hela_overflow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_hela_overflow(g, Kit.index(g, ctx))


static func _op_necro_hit(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	var here := Kit.here(g, ctx)
	Kit.choose(g, here, 2 if loc.count(Sym.THUG) > 0 else 1)


static func _op_revive_fenris(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	if not g.has_threat_rule("fenris"):
		Kit.place_threat(g, g.villain.location, "fenris")


static func _hela_overflow(g: GameController, index: int) -> void:
	for loc in g.locations:
		if loc.has_passive("fenris"):
			loc.threat.requirements[Sym.ATTACK] += 1
			g.log_msg("  Fenris Wolf erhält 1 Leben.")
			return
	Kit.place_threat(g, index, "necroswords")
