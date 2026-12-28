extends VillainBehaviour
## Morlun: whoever is knocked out leaves the game for good and a new hero comes (HeroReplacement);
## the fourth one loses the match (data: ko_limit).

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")

## Fierce Hunting: until the end of this plan heroes with crises cannot prevent damage.
var hunting := false


func start_plan() -> void:
	hunting = false


func on_villain_turn_end(_g: GameController) -> void:
	hunting = false


func hits_for_sure(g: GameController, hero: HeroState) -> bool:
	return hunting and g.crisis_tokens.has(hero)


func on_knock_out(g: GameController, h: HeroState) -> bool:
	for t: ThreatCard in g.henchmen_at(g.locations[h.location]):
		t.requirements[Sym.ATTACK] += 1
		g.log_msg("  %s erhält 1 Leben." % t.name)
	HeroReplacement.remove(g, h, HeroReplacement.ANYONE)
	for entry: Dictionary in g.storyline:
		if entry.type == "villain" and not entry.get("facedown", false) and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("rule") == "absorption"):
			g.villain.health += 2
			g.villain.max_health = maxi(g.villain.max_health, g.villain.health)
			g.log_msg("  Life Force Absorption · Morlun erhält 2 Leben (%d)." % g.villain.health)
			return true
	return false


func bam_targets(g: GameController) -> Array:
	return BamHits.only(Rules.present(g, g.villain.location))


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var here := int(ctx.get("location", g.villain.location))
	match key:
		"bam", "daemos":
			var prey := Rules.present(g, here)
			if key == "daemos" and prey.is_empty():
				Kit.discard_civilians(g, g.locations[here], -1)
			Kit.choose(g, prey, 2)
		"overflow":
			if not Rules.present(g, here).is_empty():
				Kit.choose(g, Rules.present(g, here), 1)
			else:
				_pass_on(g, here, ctx.token)
		"absorption":
			g.log_msg("  Life Force Absorption wirkt, solange die Karte offen in der Storyline liegt.")
		"hunting":
			hunting = true
			g._add_steps([g.trigger_bam.bind(true), _drop_crises.bind(g)])
		"sensing", "jennix":
			var steps := []
			for i: int in [here] + g.neighbors(here):
				steps.append(_mark.bind(g, i))
			if key == "jennix":
				steps.append(_drain.bind(g))
			g._add_steps(steps)
		"bora":
			for i: int in g.neighbors(here):
				g._add_steps([_strike.bind(g, i, 1)])
		"karn":
			_hunt(g, ctx)
		"verna":
			Kit.choose(g, g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated), 1)


static func _strike(g: GameController, index: int, amount: int) -> void:
	Kit.choose(g, Rules.present(g, index), amount)


static func _mark(g: GameController, index: int) -> void:
	Kit.choose(g, Rules.present(g, index), 1, true)


static func _drain(g: GameController) -> void:
	Kit.damage(g, g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated and g.crisis_tokens.has(h)), 1)


static func _drop_crises(g: GameController) -> void:
	for h: HeroState in g.heroes:
		if g.crisis_tokens.erase(h):
			g.log_msg("  %s legt alle Krisenmarker ab." % h.name)


## Nobody there: the piece goes on clockwise to the next free slot.
static func _pass_on(g: GameController, from: int, token: String) -> void:
	for step in range(1, g.locations.size()):
		var i := (from + step) % g.locations.size()
		if g.locations[i].free_slots() > 0:
			g.log_msg("  Überlauf in %s → %s." % [g.locations[from].name, g.locations[i].name])
			g.place_token(i, token)
			return


## Karn rides to the next location clockwise with heroes and without a threat.
static func _hunt(g: GameController, ctx: Dictionary) -> void:
	var from: LocationState = g.locations[ctx.location]
	for step in range(1, g.locations.size()):
		var loc: LocationState = g.locations[(from.index + step) % g.locations.size()]
		if not loc.has_active_threat() and loc.hidden_threat == null and not Rules.present(g, loc.index).is_empty():
			loc.threat = from.threat
			from.threat = null
			g.log_msg("  %s zieht nach %s." % [loc.threat.name, loc.name])
			g.cue({"kind":"notice", "title":loc.threat.name, "location":loc.index, "message":"Zieht nach " + loc.name})
			_strike(g, loc.index, 2)
			return
	_strike(g, from.index, 2)
