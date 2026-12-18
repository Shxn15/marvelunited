extends VillainBehaviour
## Carnage: every K.O. adds one Brood before the BAM!.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.advance_plot(1)
	return g.game_over


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("carnage_overflow", _op_carnage_overflow)
	library.register("infect_all", _op_infect_all)
	library.register("infect_one", _op_infect_one)


static func _op_carnage_overflow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_carnage_overflow(g, Kit.index(g, ctx))


static func _op_infect_all(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_infect(Kit.location(g, ctx), true)


static func _op_infect_one(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_infect(Kit.location(g, ctx), false)


static func _infect(loc: LocationState, all: bool) -> void:
	for i in loc.tokens.size():
		if loc.tokens[i] == Sym.CIVILIAN and i not in loc.marked_slots:
			loc.marked_slots.append(i)
			if not all:
				break


static func _carnage_overflow(g: GameController, origin: int) -> void:
	var maximum := Rules.most_civilians(g)
	if maximum == 0:
		return
	var distance := Rules.next_location(g, origin, func(l): return l.count(Sym.CIVILIAN) == maximum)
	var loc: LocationState = g.locations[(origin + distance) % g.locations.size()]
	var count := loc.marked_slots.size()
	while not loc.marked_slots.is_empty():
		loc.remove_token(Sym.CIVILIAN, loc.marked_slots[0])
	g.log_msg("  %s · %d markierte Zivilisten abgelegt." % [loc.name, count])
	g.advance_plot(count)
