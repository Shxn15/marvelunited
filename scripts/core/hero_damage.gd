class_name HeroDamage
extends RefCounted
## Damage to heroes: protection, bodyguards, Martial Artist and Moon Knight
## redirects, discards and knock-outs.

const VillainRules := preload("res://scripts/core/villain_rules.gd")


## Schaden an einem Helden: pro Schaden 1 Handkarte unter das eigene Deck.
static func damage_hero(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko or amount <= 0:
		return
	if h.invulnerable:
		g.log_msg("  %s ist unverwundbar." % h.name)
		return
	var loc: LocationState = g.locations[h.location]
	if loc.has_passive("extra_damage") or (loc.has_passive("traps") and loc.tokens.is_empty()):
		amount += 1
	if not _bodyguards(g, h).is_empty():
		g._add_steps([g._offer_bodyguard.bind(h, amount)])
		return
	_apply_hero_damage(g, h, amount)


static func _bodyguards(g: GameController, h: HeroState) -> Array:
	return g.heroes.filter(func(other): return other != h and other.bodyguard and not other.ko and not other.eliminated and other.location == h.location)


static func _offer_bodyguard(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable:
		return
	var guards := _bodyguards(g, h)
	if guards.is_empty():
		_apply_hero_damage(g, h, amount)
		return
	var options := [{"label":h.name + " erleidet den Schaden", "value":h}]
	for guard in guards:
		options.append({"label":guard.name + " übernimmt den Schaden", "value":guard})
	var choose := func(recipient: HeroState):
		_apply_hero_damage(g, recipient, amount)
	g.ask("Dora Milaje · Schaden übernehmen?", options, choose, guards[0], "option")


static func _apply_hero_damage(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable or amount <= 0:
		return
	if g.plan_psionic_field and h not in g.psionic_protected:
		g.psionic_protected.append(h)
		amount -= 1
		g.log_msg("  Psionic Energy Field verhindert einen Schaden bei " + h.name + ".")
		if amount <= 0:
			return
	if h.moon_knight_suit:
		g._add_steps([g._moon_suit_evade.bind(h)])
		return
	if h.martial_artist and not HeroEffects._targets(g,h.location,1).is_empty():
		g._add_steps([g._redirect_martial_damage.bind(h, amount)])
		return
	_deal_hero_damage(g, h, amount)


static func _deal_hero_damage(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable or amount <= 0:
		return
	if protects_last_card(g, h):
		amount = mini(amount, maxi(0, h.hand.size() - 1))
		if amount <= 0:
			g.log_msg("  Die letzte Handkarte ist geschützt.")
			return
	if not h.hand.is_empty() and g.locations[h.location].has_passive("crisis_on_hit"):
		g.add_crisis(h)
	g.cue({"kind":"damage","actor":h,"amount":amount})
	g.log_msg("  %s erleidet %d Schaden." % [h.name, amount])
	MatchStats.on_damage(g, h, amount)
	var steps: Array = []
	for i in amount:
		steps.append(g._discard_for_damage.bind(h, i + 1, amount))
	g._add_steps(steps)


static func protects_last_card(g: GameController, h: HeroState) -> bool:
	if h.protect_last_card:
		return true
	for entry in g.storyline:
		if entry.get("type") == "hero" and entry.get("hero") == h and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.special_effects.any(func(effect): return effect.get("op") == "immortality"):
				return true
	return false


## step/steps: which discard of one damage this is ("1 of 2"); the view shows it.
static func _discard_for_damage(g: GameController, h: HeroState, step := 1, steps := 1) -> void:
	if h.ko or h.hand.is_empty() or (protects_last_card(g, h) and h.hand.size() == 1):
		return
	var options: Array = []
	for i in h.hand.size():
		options.append({"label": h.hand[i].name, "value": i, "card_index": i})
	g.ask("%s erleidet Schaden. Wähle eine Handkarte zum Abwerfen." % h.name, options, g._discard_card.bind(h), h, "discard")
	if g.pending.get("kind") == "discard":
		g.pending["step"] = step
		g.pending["steps"] = steps


## Read-only outlook on the damage discards still to resolve, for the view: the hero
## who chooses now, which discard of the damage this is, whether the remaining
## discards take the last hand card (K.O.), and the heroes hit after this one in order.
## Empty when no damage discard is open.
static func discard_outlook(g: GameController) -> Dictionary:
	if g.pending.get("kind") != "discard" or not g.pending.get("chooser") is HeroState:
		return {}
	var h: HeroState = g.pending.chooser
	var step := int(g.pending.get("step", 1))
	var steps := int(g.pending.get("steps", 1))
	var later: Array = []
	for queued: Callable in g._queue:
		var args := queued.get_bound_arguments()
		if args.is_empty() or not args[0] is HeroState or args[0] == h or args[0] in later:
			continue
		if queued.get_method() in ["damage_hero", "_offer_bodyguard", "_discard_for_damage"]:
			later.append(args[0])
	var left := steps - step + 1
	return {"hero": h, "step": step, "steps": steps, "later": later,
		"knock_out": not protects_last_card(g, h) and left >= h.hand.size()}


static func _discard_card(g: GameController, index: int, h: HeroState) -> void:
	var card: HeroCard = h.hand.pop_at(index)
	h.deck.put_bottom(card)
	g.log_msg("  %s legt \"%s\" unter das Deck." % [h.name, card.name])
	if h.hand.is_empty():
		_knock_out(g, h)


static func _knock_out(g: GameController, h: HeroState) -> void:
	if h.ko:
		return
	h.ko = true
	g.log_msg("  [color=#ff6666][b]%s ist K.O.![/b][/color]" % h.name)
	MatchStats.on_knock_out(g, h)
	if g.solo_mode():
		g._lose("%s ist K.O. – im S.H.I.E.L.D.-Solomodus endet die Partie sofort." % h.name)
		return
	VillainRules.on_ko(g, h)


static func _redirect_martial_damage(g: GameController, h: HeroState, amount: int) -> void:
	if amount <= 0 or h.ko or h.invulnerable or g.game_over:
		return
	var options := HeroEffects._targets(g, h.location, 1)
	if options.is_empty():
		_deal_hero_damage(g, h, amount)
		return
	options.append({"label":"Schaden selbst erleiden","value":"self"})
	var choose := func(kind: String):
		if kind == "self":
			_deal_hero_damage(g, h, 1)
		else:
			HeroEffects._hit(g, h.location, kind, 1)
		if amount > 1:
			g._add_steps([g._redirect_martial_damage.bind(h, amount - 1)])
	g.ask("Martial Artist · Schaden umleiten", options, choose, h, "option")


static func _moon_suit_evade(g: GameController, h: HeroState) -> void:
	if h.ko or h.eliminated or g.game_over:
		return
	var options := []
	for loc in g.locations:
		if loc.index != h.location:
			options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		g.move_hero(h,index)
		g.log_msg("  Moon Knight’s Suit verhindert den Schaden.")
	g.ask("Moon Knight’s Suit · Ausweichort wählen", options, choose, h, "location")
