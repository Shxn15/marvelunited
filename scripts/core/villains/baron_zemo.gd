extends VillainBehaviour
## Baron Zemo: at the end of a hero's turn each crisis token of that hero covers one
## symbol of the card just played, instead of the location's end-of-turn effects.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func replaces_end_of_turn(g: GameController, hero: HeroState) -> bool:
	# Cover the card that was played, before a location can exchange it or
	# remove a Crisis token. Its replacement never inherits these markers.
	cover_symbols(g, hero, g.turn.get("entry", {}))
	return true


func cover_symbols(g: GameController, h: HeroState, entry: Dictionary) -> void:
	if not g.crisis_tokens.has(h) or entry.is_empty():
		return
	var symbols: Array = g.story_symbols(entry)
	var options := []
	for s in symbols:
		if not options.any(func(opt: Dictionary) -> bool: return opt.value == s):
			options.append({"label": Sym.label(s), "value": s})
	var cover := func(sym: String) -> void:
		g.remove_crisis(h)
		if not entry.has("covered"):
			entry.covered = []
		entry.covered.append(sym)
		g.log_msg("  Krise verdeckt " + Sym.label(sym) + ".")
		cover_symbols(g, h, entry)
	g.ask("Zemo · Welches Symbol wird verdeckt?", options, cover, h)


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("beetle", _op_beetle)
	library.register("discard_civilian", _op_discard_civilian)
	library.register("nearest_crisis", _op_nearest_crisis)


static func _op_beetle(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	Kit.discard(g, loc, Sym.THUG)


static func _op_discard_civilian(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	Kit.discard(g, loc, Sym.CIVILIAN)


static func _op_nearest_crisis(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_nearest_crisis(g, Kit.index(g, ctx))


static func _nearest_crisis(g: GameController, index: int) -> void:
	for i in g.locations.size():
		var targets := Rules.present(g, (index + i) % g.locations.size())
		if not targets.is_empty():
			Kit.choose(g, targets, 1, true)
			return
