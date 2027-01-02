class_name Equipment
extends RefCounted
## The optional rule "Ausrüstung" (scenario challenges.equipment): a hero with equipment cards plays
## without the double wild and may use the cards: most on his turn, shields in a villain turn, Mjolnir
## in the draw step. MatchChallenges.prepare_deck deals them out. Used cards lie face down until they
## are recharged (EquipmentCard.recharge); EquipmentCharge says how.

const Charge := preload("res://scripts/core/equipment_charge.gd")
const KIND := "equipment"
const PULL := "pull"
## What a card does on its hero's turn. Battery has an action of its own (Peni Parker).
const TURN_USES := ["web_shooters", "spider_arms", "spear", "carter_shield", "hell_cycle", "hellfire_chain", "scepter"]
## Cards that take 1 damage from any hero at their hero's location in a villain turn.
const SHIELDS := ["hard_light_shield", "carter_shield"]
const SHIELD_GUARD := "equipment_shield"


static func register_into(library: EffectLibrary) -> void:
	library.register_action(KIND, _offers, _use, "Ausrüstung")
	library.register_guard(SHIELD_GUARD, "dodge", 15, _shield)
	library.register("share_equipment", _share)
	Charge.register_into(library)


static func faceup(h: HeroState, use := "") -> Array:
	return h.equipment.filter(func(c: EquipmentCard) -> bool: return c.faceup and (use.is_empty() or c.use == use))


static func used(h: HeroState, use: String) -> Array:
	return h.equipment.filter(func(c: EquipmentCard) -> bool: return not c.faceup and c.use == use)


## An effect recharges this equipment of the active hero at the end of the turn.
static func charge_later(g: GameController, use: String) -> void:
	g.turn["charge"] = g.turn.get("charge", []) + [use]
	for card: EquipmentCard in used(g.active_hero(), use):
		g.log_msg("  %s wird am Ende des Zugs aufgeladen." % card.name)


## Turns a used card over; one that cannot be recharged leaves the game.
static func spend(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	card.faceup = false
	if card.recharge.is_empty():
		h.equipment.erase(card)
	g.log_msg("  %s verwendet %s." % [h.name, card.name])


static func _offers(g: GameController) -> Array:
	var h := g.active_hero()
	var offers := []
	for card: EquipmentCard in faceup(h):
		if card.use in TURN_USES and _has_target(g, h, card.use):
			offers.append({"kind":KIND, "id":card.id, "symbol":KIND, "name":card.name, "label":"%s · %s" % [card.name, card.text]})
	return offers


static func _has_target(g: GameController, h: HeroState, use: String) -> bool:
	match use:
		"spear":
			return not _thugs(g, h).is_empty()
		"carter_shield":
			return HeroEffects.SharedOps._has_neighbour_target(g, h)
		"hellfire_chain":
			return HeroEffects.can_redirect_attack(g, h) or not HeroEffects._targets(g, h.location, 1).is_empty()
	return true


static func _use(g: GameController, action: Dictionary) -> void:
	var h := g.active_hero()
	for card: EquipmentCard in faceup(h):
		if card.id != str(action.get("id", "")) or card.use not in TURN_USES or not _has_target(g, h, card.use):
			continue
		match card.use:
			"web_shooters", "spider_arms":
				_ask_use(g, h, card)
			"spear":
				_ask_place(g, h, card, _thugs(g, h), "Wo besiegst du 1 Handlanger?", g.defeat_thug, ChoiceSpots.attacks(1))
			"scepter":
				_ask_place(g, h, card, range(g.locations.size()), "Wohin kommen 2 Handlanger?", _scepter.bind(g, h), ChoiceSpots.harm("+2 Handlanger"))
			"carter_shield":
				spend(g, h, card)
				HeroEffects._remote_attack(g, {"amount":1, "title":card.name}, {"hero":h})
			"hellfire_chain":
				spend(g, h, card)
				HeroEffects.SharedOps.throw_at(g, h, 2, [], card.name)
			"hell_cycle":
				spend(g, h, card)
				HeroEffects._bonus_actions(g, {"tokens":{Sym.MOVE:1}}, {})
		return


static func _ask_use(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	var options := []
	for symbol: String in [Sym.MOVE] if card.use == "web_shooters" else [Sym.HEROIC, Sym.ATTACK]:
		options.append({"label":"1 " + Sym.label(symbol), "value":symbol})
	if card.use == "web_shooters" and not _near(g, h).is_empty():
		options.append({"label":"1 Person heranziehen", "value":PULL, "picture":Sym.CIVILIAN})
	options.append({"label":"Doch nicht", "value":""})
	g.ask("%s · Wofür?" % card.name, options, _apply.bind(g, h, card), h, "option")


## The card is used once its place is chosen.
static func _ask_place(g: GameController, h: HeroState, card: EquipmentCard, places: Array, question: String, then: Callable, look: Dictionary) -> void:
	var options := places.map(func(i: int) -> Dictionary: return {"label":g.locations[i].name, "value":i, "location":i})
	var go := func(i: int) -> void:
		if i < 0:
			return
		spend(g, h, card)
		then.call(i)
	g.ask("%s · %s" % [card.name, question], options + [{"label":"Doch nicht", "value":-1}], go, h, "location", look)


static func _thugs(g: GameController, h: HeroState) -> Array:
	return ([h.location] + g.neighbors(h.location)).filter(func(i: int) -> bool: return g.locations[i].count(Sym.THUG) > 0)


## 2 thugs at `place`, then two attacks anywhere else.
static func _scepter(place: int, g: GameController, h: HeroState) -> void:
	var overflowed := {}
	g._add_steps([g.place_token.bind(place, Sym.THUG, "", overflowed), g.place_token.bind(place, Sym.THUG, "", overflowed),
		_scepter_attack.bind(g, h, place)])


static func _scepter_attack(g: GameController, h: HeroState, except: int) -> void:
	var options := []
	for loc: LocationState in g.locations:
		if loc.index != except and not HeroEffects._targets(g, loc.index, 2).is_empty():
			options.append({"label":loc.name, "value":loc.index, "location":loc.index})
	if options.is_empty():
		g.log_msg("  Scepter · Kein Ziel an einem anderen Ort.")
		return
	g.ask("Scepter · Wo greifst du zweimal an?", options, func(i: int) -> void: HeroEffects._attack(g, h, i, 2), h, "location", ChoiceSpots.attacks(2))


## Whether somebody at the location of `h` can take 1 damage from him now.
static func shields(g: GameController, h: HeroState) -> bool:
	return not _holders(g, h).is_empty()


static func _holders(g: GameController, h: HeroState) -> Array:
	var result := []
	if g.villain.resolving:
		for other: HeroState in g.heroes_at(h.location):
			if not other.ko and not other.eliminated:
				for card: EquipmentCard in faceup(other):
					if card.use in SHIELDS:
						result.append({"label":"%s · %s" % [other.name, card.name], "value":[other, card], "art":card.art})
	return result


static func _shield(g: GameController, h: HeroState, amount: int) -> bool:
	var options := _holders(g, h)
	if options.is_empty():
		return false
	options.append({"label":"Nein", "value":[]})
	var choose := func(choice: Array) -> void:
		if choice.is_empty():
			HeroDamage.reduced(g, h, amount, SHIELD_GUARD)
			return
		spend(g, choice[0], choice[1])
		g.log_msg("  %s ignoriert 1 Schaden." % h.name)
		if amount > 1 and not _shield(g, h, amount - 1):
			HeroDamage.reduced(g, h, amount - 1, SHIELD_GUARD)
	g.ask("%s erleidet %d Schaden · Mit Ausrüstung 1 davon ignorieren?" % [h.name, amount], options, choose, h, "option")
	return true


static func _apply(choice: String, g: GameController, h: HeroState, card: EquipmentCard) -> void:
	if choice.is_empty():
		return
	spend(g, h, card)
	if choice == PULL:
		g.ask("%s · Wen ziehst du heran?" % card.name, _near(g, h), _pull.bind(g, h), h, "option", ChoiceSpots.move())
	else:
		HeroEffects._bonus_actions(g, {"tokens":{choice:1}}, {})


## One option for every kind of person next door, if there is room here.
static func _near(g: GameController, h: HeroState) -> Array:
	var options := []
	if g.locations[h.location].free_slots() <= 0:
		return options
	for i: int in g.neighbors(h.location):
		for token: String in [Sym.CIVILIAN, Sym.THUG, Sym.DOOMBOT]:
			var slot: int = g.locations[i].tokens.find(token)
			if slot >= 0 and not options.any(func(o: Dictionary) -> bool: return o.location == i and o.target == token):
				options.append({"label":"%s · %s" % [g.locations[i].name, Sym.label(token)], "value":{"from":i, "token":token},
					"location":i, "target":token, "slot":slot})
	return options


static func _pull(from: Dictionary, g: GameController, h: HeroState) -> void:
	var origin: LocationState = g.locations[from.from]
	var here: LocationState = g.locations[h.location]
	var slot := origin.tokens.find(from.token)
	var marked := slot in origin.marked_slots
	if here.free_slots() <= 0 or not origin.remove_token(from.token, slot):
		return
	here.add_token(from.token)
	if marked:
		here.marked_slots.append(here.tokens.size() - 1)
	g.log_msg("  %s zieht %s von %s nach %s." % [h.name, Sym.label(from.token), origin.name, here.name])


# ---------------------------------------------------------------- Horizon Labs

static func _all_used(g: GameController) -> Array:
	var result := []
	for h: HeroState in g.heroes:
		if not h.ko and not h.eliminated:
			for card: EquipmentCard in h.equipment:
				if not card.faceup:
					result.append({"label":"%s · %s" % [h.name, card.name], "value":card})
	return result


static func can_share(g: GameController, h: HeroState) -> bool:
	return not faceup(h).is_empty() and not _all_used(g).is_empty()


static func _share(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var mine := faceup(h).map(func(c: EquipmentCard) -> Dictionary: return {"label":c.name, "value":c})
	var others := _all_used(g)
	if mine.is_empty() or others.is_empty():
		return
	var give := func(card: EquipmentCard) -> void:
		var charge := func(other: EquipmentCard) -> void:
			spend(g, h, card)
			other.faceup = true
			g.log_msg("  %s ist wieder aufgeladen." % other.name)
		g.ask("Horizon Labs · Welche Ausrüstung lädst du auf?", others, charge, h, "option")
	g.ask("Horizon Labs · Welche eigene Ausrüstung drehst du um?", mine, give, h, "option")
