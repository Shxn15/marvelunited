extends RefCounted
## Boom-Boom: special abilities (effect ops in data/heroes/boom_boom.json). Meltdown is the
## shared op remote_attack.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const TITLE := "Time Bomb"


static func register_into(library: EffectLibrary) -> void:
	library.register("time_bomb", _plant)
	library.register_hook("villain_turn_start", _due)


static func _plant(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	for i: int in [h.location] + g.neighbors(h.location):
		options.append({"label":g.locations[i].name, "value":i})
	var put := func(i: int) -> void:
		var loc: LocationState = g.locations[i]
		loc.bombs += 1
		g.log_msg("  %s · Die Bombe liegt in %s. Sie explodiert zu Beginn des nächsten Schurkenzugs." % [TITLE, loc.name])
		g.cue({"kind":"notice", "title":TITLE, "location":i, "message":"Die Bombe tickt in %s." % loc.name})
	g.ask("%s · Wo liegt die Bombe?" % TITLE, options, put, h, "location", ChoiceSpots.harm("1 Schaden für alles hier"))


## Start of the villain turn, before the master plan: one bomb after the other.
static func _due(g: GameController) -> Array:
	var steps := []
	for loc: LocationState in g.locations:
		for n in loc.bombs:
			steps.append_array([_spark.bind(g, loc), _explode.bind(g, loc)])
	return steps


## The token lies there until everybody has seen it.
static func _spark(g: GameController, loc: LocationState) -> void:
	if loc in g.locations and loc.bombs > 0:
		g.log_msg("  [b]%s[/b] · Die Bombe in %s explodiert." % [TITLE, loc.name])
		g.cue({"kind":"notice", "title":TITLE, "location":loc.index, "message":"Die Bombe in %s explodiert!" % loc.name, "blast":true})


## "EVERYTHING else" (CMON FAQ on Hulk Smash!): every hero, thug, henchman and a villain who can
## be hit take 1 damage; the civilians are discarded, not rescued.
static func _explode(g: GameController, loc: LocationState) -> void:
	if loc not in g.locations or loc.bombs <= 0:
		return
	loc.bombs -= 1
	g.effect_location = loc.index
	var steps := []
	for target: Dictionary in HeroEffects._targets(g, loc.index, 1):
		for n in (loc.count(Sym.THUG) if target.value == "thug" else 1):
			steps.append(HeroEffects._hit.bind(g, loc.index, target.value, 1))
	for h: HeroState in g.heroes_at(loc.index):
		if not h.ko and not h.eliminated:
			steps.append(g.damage_hero.bind(h, 1))
	steps.append(Kit.discard_civilians.bind(g, loc, -1))
	g._add_steps(steps)
