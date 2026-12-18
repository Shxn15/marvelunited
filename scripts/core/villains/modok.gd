extends VillainBehaviour
## M.O.D.O.K. turns hero cards face down; the heroes lose when every hero card in the
## storyline is face down. He starts with "Preparation" (data: first_card) and moves
## "Psionic Powers" away from the heroes' start.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, _threats: Array, start: int) -> void:
	var here: LocationState = g.locations[start]
	if here.has_passive("face_down"):
		var dest: LocationState = g.locations[(start + 1) % g.locations.size()]
		var swap := here.threat
		here.threat = dest.threat
		dest.threat = swap


func on_storyline_flipped(g: GameController) -> void:
	var any := false
	for entry in g.storyline:
		if entry.type == "hero":
			if not entry.get("facedown", false):
				return
			any = true
	if any:
		g._lose("Alle Heldenkarten in der Storyline sind verdeckt.")


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "OFFEN  %d" % g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero" and not e.get("facedown", false)).size()


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("accelerate", _op_accelerate)
	library.register("chameleon", _op_chameleon)
	library.register("flip_hero", _op_flip_hero)
	library.register("modok_bam", _op_modok_bam)
	library.register("spot", _op_spot)
	library.register("technopathy", _op_technopathy)
	library.register("transferral", _op_transferral)


static func _op_accelerate(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	g.villain_delay -= 1


static func _op_chameleon(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var here := Kit.here(g, ctx)
	Kit.choose(g, here, _symbols(g, Sym.ATTACK))


static func _op_flip_hero(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	Rules.flip_heroes(g, 1)


static func _op_modok_bam(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var bonus := Kit.story_count(g, "transferral", true) if ctx.get("printed", false) else 0
	Rules.flip_heroes(g, 1 + bonus)


static func _op_spot(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	Rules.flip_heroes(g, _symbols(g, Sym.HEROIC))


static func _op_technopathy(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	_technopathy(g)


static func _op_transferral(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	# Continuous text is read from the face-up storyline at BAM! time.
	g.log_msg("  " + str(g.storyline.back().card.name) + " bleibt aktiv.")


static func _technopathy(g: GameController) -> void:
	if not g.heroes.any(func(h): return not h.ko and h.total_tokens() > 0):
		Rules.flip_heroes(g, 2)
		return
	var decide := func(flip: bool):
		if flip:
			Rules.flip_heroes(g, 2)
		else:
			for h in g.heroes:
				if not h.ko:
					for s in h.tokens:
						h.tokens[s] = 0
	g.ask("Technopathy", [{"label":"Alle Aktionsmarker ablegen","value":false},
		{"label":"2 Heldenkarten umdrehen","value":true}], decide)


static func _symbols(g: GameController, symbol: String) -> int:
	var index: int = g.storyline.size()
	var count := 0
	for i in 2:
		var entry: Dictionary = g.previous_hero_entry(index)
		if entry.is_empty():
			break
		index = g.storyline.rfind(entry, index - 1)
		count += g.story_symbols(entry).count(symbol)
	return count
