class_name HeroDamage
extends RefCounted
## Damage to heroes: invulnerability, the heroes' guards (registered by their
## rule files), discards and knock-outs.

## Key in HeroState.guards: the heroes this one keeps from all damage until the start of his next turn.
const SHELTERS := "shelters"
const VillainRules := preload("res://scripts/core/villain_rules.gd")


## Schaden an einem Helden: pro Schaden 1 Handkarte unter das eigene Deck.
## Heroes' lasting protections (EffectLibrary guards, registered by the hero rule
## files) are asked at three points: "cover" (another hero takes the damage),
## "dodge" (the hit hero avoids or redirects it) and "last_card".
static func damage_hero(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko or g.protected_from_plan(h) or amount <= 0:
		return
	var firm := unpreventable(g, h)
	if h.invulnerable and not firm:
		g.log_msg("  %s ist unverwundbar." % h.name)
		return
	amount += extra_damage(g, h)
	for guard: Dictionary in g.effects.guards("cover"):
		if guard.handler.call(g, h, amount):
			return
	_apply_hero_damage(g, h, amount)


## Damage no effect can prevent, reduce or ignore; another hero may still take it.
static func unpreventable(g: GameController, h: HeroState) -> bool:
	return g.villain.resolving and (g.has_threat_rule("unpreventable") or g.villain.behaviour.hits_for_sure(g, h))


static func sheltered(g: GameController, h: HeroState) -> bool:
	return g.heroes.any(func(other: HeroState) -> bool: return h in other.guards.get(SHELTERS, []))


## What the threat at the hero's location adds to any damage there.
static func extra_damage(g: GameController, h: HeroState) -> int:
	var loc: LocationState = g.locations[h.location]
	if loc.has_passive("extra_damage") or (loc.has_passive("traps") and loc.tokens.is_empty()) \
			or loc.has_passive("extra_damage_mutants" if h.mutant else "extra_damage_humans") or flooded(g, loc):
		return 1
	return 0


## Underwater: the threat works only while crisis tokens lie at its location.
static func flooded(g: GameController, loc: LocationState) -> bool:
	return loc.has_passive("underwater") and g.crisis_tokens.has(loc)


## Damage that passed the covering heroes (a cover guard calls this for the hero it chose).
static func _apply_hero_damage(g: GameController, h: HeroState, amount: int) -> void:
	if unpreventable(g, h):
		_deal_hero_damage(g, h, amount, true)
		return
	if h.ko or h.invulnerable or amount <= 0:
		return
	if sheltered(g, h):
		g.log_msg("  %s kann keinen Schaden erleiden." % h.name)
		return
	if g.plan_psionic_field and h not in g.psionic_protected:
		g.psionic_protected.append(h)
		amount -= 1
		g.log_msg("  %s verhindert einen Schaden bei %s." % [g.effect_titles.get("psionic_field", ""), h.name])
		if amount <= 0:
			return
	for guard: Dictionary in g.effects.guards("dodge"):
		if guard.handler.call(g, h, amount):
			return
	_deal_hero_damage(g, h, amount)


## What is left after the guard `id` took its part: the guards behind it are asked next.
static func reduced(g: GameController, h: HeroState, amount: int, id: String) -> void:
	var behind := false
	for guard: Dictionary in g.effects.guards("dodge"):
		if behind and amount > 0 and guard.handler.call(g, h, amount):
			return
		behind = behind or guard.id == id
	_deal_hero_damage(g, h, amount)


## The damage itself: discards, crisis on hit, the cue for the view.
static func _deal_hero_damage(g: GameController, h: HeroState, amount: int, unavoidable := false) -> void:
	if h.ko or (h.invulnerable and not unavoidable) or amount <= 0:
		return
	if not unavoidable and protects_last_card(g, h):
		amount = mini(amount, maxi(0, h.hand.size() - 1))
		if amount <= 0:
			g.log_msg("  Die letzte Handkarte ist geschützt.")
			return
	if not h.hand.is_empty() and g.locations[h.location].has_passive("crisis_on_hit"):
		g.add_crisis(h)
	g.cue({"kind":"damage","actor":h,"amount":amount})
	g.log_msg("  %s erleidet %d Schaden." % [h.name, amount])
	MatchStats.on_damage(g, h, amount)
	if g.commander != null:
		BattlePlans.damaged(g.commander)
	for hook: Callable in g.effects.hooks("damaged"):
		hook.call(g, h, amount)
	if g.riders and g.riders.in_turn:
		g.riders.damaged = true
	if unavoidable:
		for i in amount:
			g._add_steps([g._discard_for_damage.bind(h, i + 1, amount, true)])
		return
	for guard: Dictionary in g.effects.guards("discard"):
		if guard.handler.call(g, h, amount):
			return
	discard_sequence(g, h, amount)


static func discard_sequence(g: GameController, h: HeroState, amount: int) -> void:
	var steps: Array = []
	for i in amount:
		steps.append(g._discard_for_damage.bind(h, i + 1, amount))
	g._add_steps(steps)


static func protects_last_card(g: GameController, h: HeroState) -> bool:
	for guard: Dictionary in g.effects.guards("last_card"):
		if guard.handler.call(g, h):
			return true
	return false


## step/steps: which discard of one damage this is ("1 of 2"); the view shows it.
static func _discard_for_damage(g: GameController, h: HeroState, step := 1, steps := 1, unavoidable := false) -> void:
	if h.ko or h.hand.is_empty() or (not unavoidable and protects_last_card(g, h) and h.hand.size() == 1) or BattlePlans.talks(g, h, unavoidable):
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
		if queued.get_method() in ["damage_hero", "_guard_step", "_discard_for_damage"]:
			later.append(args[0])
	var left := steps - step + 1
	return {"hero": h, "step": step, "steps": steps, "later": later,
		"knock_out": not protects_last_card(g, h) and left >= h.hand.size()}


static func _discard_card(g: GameController, index: int, h: HeroState) -> void:
	var card: HeroCard = h.hand.pop_at(index)
	h.deck.put_bottom(card)
	g.log_msg("  %s legt \"%s\" unter das Deck." % [h.name, card.name])
	g.villain.behaviour.on_card_discarded(g, card)
	if h.hand.is_empty():
		_knock_out(g, h)


static func _knock_out(g: GameController, h: HeroState) -> void:
	if h.ko:
		return
	h.ko = true
	Equipment.Charge.knocked_out(g, h)
	g.log_msg("  [color=#ff6666][b]%s ist K.O.![/b][/color]" % h.name)
	MatchStats.on_knock_out(g, h)
	if g.solo_mode():
		if not g.score.is_empty():
			g.villain.behaviour.on_knock_out(g, h)
		g._lose("%s ist K.O. – im S.H.I.E.L.D.-Solomodus endet die Partie sofort." % h.name)
		return
	if g.super_villain != null:
		SuperHeroCards.knocked_out(g, h)
	VillainRules.on_ko(g, h)
