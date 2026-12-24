extends VillainBehaviour
## Sebastian Shaw takes at most 1 damage each hero turn, and the hero who damages him
## takes 2. The Hellfire Club henchmen heal or strike again with Hellfire Club Power.
## Heroes with crisis tokens play a random card and then drop all of them (data:
## hero_crisis_play "random_all").

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const HIT := "shaw_hit"


func limit_villain_damage(g: GameController, amount: int) -> int:
	if g.villain.resolving or g.turn.is_empty():
		return amount
	if g.turn.get(HIT, false):
		g.log_msg("  Sebastian Shaw kann in diesem Zug keinen weiteren Schaden erleiden.")
		return 0
	g.turn[HIT] = true
	return mini(amount, 1)


func on_villain_damaged(g: GameController, _amount: int) -> void:
	var h := g.active_hero()
	if h != null and not g.villain.resolving and g.phase == GameController.Phase.HERO_ACTIONS and not h.ko:
		g.log_msg("  Sebastian Shaw absorbiert den Treffer: %s erleidet 2 Schaden." % h.name)
		g.effect_location = g.villain.location
		g.damage_hero(h, 2)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = Kit.location(g, ctx)
	match key:
		"bam":
			if not Rules.present(g, g.villain.location).is_empty():
				g.blind_plan()
		"deception":
			for h: HeroState in g.heroes:
				if not h.ko and not h.eliminated:
					g.add_crisis(h)
		"power":
			for place: LocationState in g.locations:
				if not place.has_active_threat() or not place.threat.henchman:
					continue
				if place.threat.remaining_health() < int(place.threat.requirements.get(Sym.ATTACK, 0)):
					place.threat.progress[Sym.ATTACK] = 0
					g.log_msg("  %s erhält alle Leben zurück." % place.threat.name)
				elif place.threat.trigger == "bam":
					g.log_msg("  %s löst sein BAM! erneut aus." % place.threat.name)
					g._add_steps([g._trigger_threat.bind(place)])
		"black_queen":
			for i in [loc.index] + g.neighbors(loc.index):
				g._add_steps([_queen.bind(g, i)])
		"white_queen":
			for h: HeroState in Rules.present(g, loc.index):
				g.add_crisis(h)
			for i in g.neighbors(loc.index):
				g._add_steps([Kit.choose.bind(g, Rules.present(g, i), 1, true)])
		"crisis_all":
			for h: HeroState in Rules.present(g, loc.index):
				g.add_crisis(h)


## Black Queen: one hero there takes 1 damage per own face-up special in the storyline.
static func _queen(g: GameController, index: int) -> void:
	var options := []
	for h: HeroState in Rules.present(g, index):
		var specials := g.storyline.filter(func(e: Dictionary) -> bool:
			return e.get("hero") == h and not e.get("facedown", false) and e.card.has_special()).size()
		options.append({"label":"%s · %d Schaden" % [h.name, specials], "value":[h, specials], "location":h.location, "target":ChoiceSpots.hero(h)})
	var hit := func(pick: Array) -> void:
		g.damage_hero(pick[0], int(pick[1]))
	g.ask("Black Queen · Wer erleidet den Schaden?", options, hit, null, "hero", ChoiceSpots.harm())
