class_name DangerForecast
extends RefCounted
## Which heroes would take damage soon if they stayed where they are, and why. Read
## from the effect data, without resolving anything:
##   - a BAM! at the villain's current location (the next master plan is hidden, so
##     this is the BAM! of a K.O. or of a plan that does not move the villain),
##   - threats that strike on a printed BAM!,
##   - threats that strike a hero starting the turn there,
##   - locations that hurt at the end of a turn.
## Location rules that add damage (extra_damage, traps) are included. Effects that
## pick a hero ("one hero here") mark every hero there. Read-only.

const HIT_ONE := {"hit_one": 1, "hit_one_twice": 2, "necro_hit": 1}


## {HeroState: [{"amount": int, "reason": String, "source": "bam" | "threat" | "location"}]}
static func at_risk(g: GameController) -> Dictionary:
	var risks := {}
	if g.villain == null or g.game_over:
		return risks
	if g.villain.in_play and g.six == null:
		var ctx := {"location": g.villain.location, "printed": true}
		_scan(g, g.villain.bam_effects, ctx, risks, "bam", "BAM! am Ort von %s" % g.villain.name)
		for bam: Dictionary in g.villain.behaviour.inherited_bams(g):
			_scan(g, bam.effects, ctx, risks, "bam", "BAM! von %s" % bam.name)
	for loc: LocationState in g.locations:
		for hero: HeroState in _heroes(g, [loc.index]) if loc.bombs > 0 else []:
			_add(risks, hero, _amount(g, hero, 1) * loc.bombs, "location", "Zeitbombe")
		if not loc.has_active_threat():
			continue
		var t := loc.threat
		var ctx := {"location": loc.index, "threat": t}
		match t.trigger:
			"bam":
				_scan(g, t.effects, ctx, risks, "threat", "%s bei BAM!" % t.name)
			"hero_starts":
				_scan(g, t.effects, ctx, risks, "threat", "%s zu Zugbeginn" % t.name)
		if loc.has_passive("end_damage"):
			for hero in _heroes(g, [loc.index]):
				_add(risks, hero, _amount(g, hero, 1), "location", "%s am Zugende" % loc.name)
	return risks


## Total damage per hero, for compact markers.
static func totals(risks: Dictionary) -> Dictionary:
	var result := {}
	for hero in risks:
		var sum := 0
		for risk in risks[hero]:
			sum += int(risk.amount)
		result[hero] = sum
	return result


static func _scan(g: GameController, effects: Array, ctx: Dictionary, risks: Dictionary, source: String, reason: String) -> void:
	for effect in effects:
		var op := str(effect.get("op", ""))
		var here := [int(ctx.location)]
		var amount := 0
		var targets: Array = []
		if op == "damage_heroes":
			var where := str(effect.get("where", "villain"))
			if where.begins_with("choose"):
				continue
			targets = _heroes(g, g.effects.resolve_locations(g, where, ctx))
			amount = int(effect.get("amount", 1))
		elif op == "hit_active":
			targets = _heroes(g, here)
			amount = 1
		elif HIT_ONE.has(op):
			targets = _heroes(g, here)
			amount = int(HIT_ONE[op])
		for hero in targets:
			_add(risks, hero, _amount(g, hero, amount), source, reason)


static func _heroes(g: GameController, locations: Array) -> Array:
	return g.heroes.filter(func(h: HeroState) -> bool:
		return not h.ko and not h.eliminated and not h.invulnerable and h.location in locations)


## Damage after the location rules that add one, as HeroDamage.damage_hero applies them.
static func _amount(g: GameController, hero: HeroState, amount: int) -> int:
	return amount + HeroDamage.extra_damage(g, hero)


static func _add(risks: Dictionary, hero: HeroState, amount: int, source: String, reason: String) -> void:
	if amount <= 0:
		return
	if not risks.has(hero):
		risks[hero] = []
	risks[hero].append({"amount": amount, "source": source, "reason": reason})
