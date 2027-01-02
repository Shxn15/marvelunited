class_name BamHits
extends RefCounted
## Which heroes a BAM! is sure to hit, known the moment it begins, so that the view can
## throw them all back in one blow. Read-only. A hero who may still avoid the hit (a
## protection, a choice between several heroes) is left out: the damage cue shows that one.
## Printed effects are read from the data, rules of a villain's own from
## VillainBehaviour.bam_targets().

const ONE_HERO := ["hit_one", "hit_one_twice"]


## `cue` is the "bam" or "six_bam" presentation cue whose effects are still queued.
static func sure(g: GameController, cue: Dictionary) -> Array:
	var targets: Array = []
	if cue.kind == "six_bam":
		targets = _queued(g)
	elif cue.has("inherited"):
		for bam: Dictionary in g.villain.behaviour.inherited_bams(g):
			if bam.name == cue.inherited:
				targets = _printed(g, bam.effects)
	else:
		targets = _printed(g, g.villain.bam_effects) + g.villain.behaviour.bam_targets(g)
	var heroes: Array = []
	for h: HeroState in targets:
		if h not in heroes and not _may_avoid(g, h):
			heroes.append(h)
	return heroes


static func _printed(g: GameController, effects: Array) -> Array:
	var targets: Array = []
	var ctx := {"location": g.villain.location}
	for effect: Dictionary in effects:
		var op := str(effect.get("op", ""))
		var where := str(effect.get("where", "villain"))
		if op == "damage_heroes" and not where.begins_with("choose"):
			for index: int in g.effects.resolve_locations(g, where, ctx):
				targets.append_array(g.VillainRules.present(g, index))
		elif op in ONE_HERO:
			targets.append_array(only(g.VillainRules.present(g, g.villain.location)))
	return targets


## "One hero": nobody has to choose while there is just one.
static func only(heroes: Array) -> Array:
	return heroes if heroes.size() == 1 else []


## The Sinister Six queue their damage together with the cue.
static func _queued(g: GameController) -> Array:
	var targets: Array = []
	for step: Callable in g._queue:
		if step.get_method() == "damage_hero":
			targets.append(step.get_bound_arguments()[0])
	return targets


static func _may_avoid(g: GameController, h: HeroState) -> bool:
	if not h.ko and not h.eliminated and HeroDamage.unpreventable(g, h):
		return false
	if h.ko or h.eliminated or h.invulnerable or HeroDamage.sheltered(g, h) or Equipment.shields(g, h) or g.protected_from_plan(h) or h in g.bam_shields:
		return true
	if (g.plan_psionic_field and h not in g.psionic_protected) or g.locations[h.location].shelter > 0:
		return true
	if h.hand.size() <= 1 and HeroDamage.protects_last_card(g, h):
		return true
	for guard: Dictionary in g.effects.guards("dodge"):
		if h.has_guard(guard.id) or _in_storyline(g, h, guard.id):
			return true
	for guard: Dictionary in g.effects.guards("cover"):
		if g.heroes_at(h.location).any(func(other: HeroState) -> bool: return other != h and other.has_guard(guard.id)):
			return true
	return false


## Some protections work as long as their card lies face up in the storyline.
static func _in_storyline(g: GameController, h: HeroState, op: String) -> bool:
	return g.storyline.any(func(entry: Dictionary) -> bool:
		return g.in_force(entry, h) and not entry.get("facedown", false) \
			and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == op))
