extends VillainBehaviour
## Green Goblin: threats start in a separate deck and come back when cleared
## (data: cleared_threats, all_threatened_loss). Hostages are freed with heroics.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, threats: Array, _start: int) -> void:
	g.villain.threat_deck = threats.duplicate()
	for loc in g.locations:
		loc.threat = null


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "GEFAHR  %d/6" % g.locations.filter(func(l: LocationState) -> bool: return l.has_active_threat()).size()


func dashboard_counter(g: GameController) -> Dictionary:
	return {"token": Sym.CIVILIAN, "count": g.villain.hostages}


func plan_returned(g: GameController, entry: Dictionary) -> void:
	if entry.get("facedown", false):
		return
	if entry.card.special_effects.any(func(e): return e.op == "goblin_formula"):
		g.villain.max_health -= 1
		g.villain.health = maxi(0, g.villain.health - 1)
		g.log_msg("  Goblin Formula verlässt die Storyline. Green Goblin verliert das zusätzliche Leben.")
		if g.villain.health == 0:
			g._win("%s wurde besiegt!" % g.villain.name)


func bam_targets(g: GameController) -> Array:
	return Rules.present(g, g.villain.location)


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("draw_threat", _op_draw_threat)
	library.register("goblin_bam", _op_goblin_bam)
	library.register("goblin_formula", _op_goblin_formula)
	library.register("kidnap", _op_kidnap)
	library.register("kraven_henchman", _op_kraven_henchman)
	library.register("split_two", _op_split_two)


static func _op_draw_threat(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	Kit.place_threat(g, Kit.index(g, ctx))


static func _op_goblin_bam(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	Kit.damage(g, Kit.here(g, ctx), 1 + Kit.story_count(g, "goblin_formula", false))


static func _op_goblin_formula(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	# Continuous text is read from the face-up storyline at BAM! time.
	g.log_msg("  " + str(g.storyline.back().card.name) + " bleibt aktiv.")


static func _op_kidnap(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	if Kit.discard(g, loc, Sym.CIVILIAN) > 0:
		g.villain.hostages += 1
		g.log_msg("  Green Goblin hält %d Zivilisten fest." % g.villain.hostages)


static func _op_kraven_henchman(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_kraven(g, Kit.location(g, ctx))


static func _op_split_two(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_split_two(g, Kit.here(g, ctx))


static func _split_two(g: GameController, targets: Array) -> void:
	var choices := []
	for i in targets.size():
		for j in range(i, targets.size()):
			var label := "%s ×2" % targets[i].name if i == j else "%s + %s" % [targets[i].name, targets[j].name]
			choices.append({"label":label, "value":[targets[i], targets[j]]})
	var split := func(pair: Array):
		if pair[0] == pair[1]:
			g.damage_hero(pair[0], 2)
		else:
			Kit.damage(g, pair, 1)
	g.ask("Lizard · 2 Schaden verteilen", choices, split)


static func _kraven(g: GameController, loc: LocationState) -> void:
	var candidate := func(l): return not l.has_active_threat() and not Rules.present(g, l.index).is_empty()
	var distance := Rules.next_location(g, loc.index, candidate)
	var dest: LocationState = g.locations[(loc.index + distance) % g.locations.size()]
	if distance > 0:
		dest.threat = loc.threat
		loc.threat = null
		g.log_msg("  Kraven zieht nach %s." % dest.name)
	Kit.damage(g, Rules.present(g, dest.index), 1)
