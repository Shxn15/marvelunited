class_name Equipment
extends RefCounted
## The optional rule "Ausrüstung" (scenario challenges.equipment): a hero with equipment cards plays
## without the double wild and may use the cards on his turn. MatchChallenges.prepare_deck deals
## them out. Used cards lie face down until they are recharged, at the start of a turn for 1 token.

const KIND := "equipment"
const PULL := "pull"


static func register_into(library: EffectLibrary) -> void:
	library.register_action(KIND, _offers, _use, "Ausrüstung")
	library.register_hook("before_draw", _recharge)
	library.register("share_equipment", _share)


static func faceup(h: HeroState, use := "") -> Array:
	return h.equipment.filter(func(c: EquipmentCard) -> bool: return c.faceup and (use.is_empty() or c.use == use))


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
		if card.use in ["web_shooters", "spider_arms"]:
			offers.append({"kind":KIND, "id":card.id, "symbol":KIND, "name":card.name, "label":"%s · %s" % [card.name, card.text]})
	return offers


static func _use(g: GameController, action: Dictionary) -> void:
	var h := g.active_hero()
	for card: EquipmentCard in faceup(h):
		if card.id != str(action.get("id", "")) or card.use not in ["web_shooters", "spider_arms"]:
			continue
		var options := []
		for symbol: String in [Sym.MOVE] if card.use == "web_shooters" else [Sym.HEROIC, Sym.ATTACK]:
			options.append({"label":"1 " + Sym.label(symbol), "value":symbol})
		if card.use == "web_shooters" and not _near(g, h).is_empty():
			options.append({"label":"1 Person heranziehen", "value":PULL, "picture":Sym.CIVILIAN})
		options.append({"label":"Doch nicht", "value":""})
		g.ask("%s · Wofür?" % card.name, options, _apply.bind(g, h, card), h, "option")
		return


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


static func _recharge(g: GameController, h: HeroState) -> Array:
	var steps := []
	for card: EquipmentCard in h.equipment:
		if not card.faceup and card.recharge == "token":
			steps.append(_offer_recharge.bind(g, h, card))
	return steps


static func _offer_recharge(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	if h.ko or h.total_tokens() == 0 or card.faceup or HeroActions.usable_tokens(g).is_empty():
		return
	var options := []
	for symbol: String in Sym.ALL:
		if int(h.tokens.get(symbol, 0)) > 0:
			options.append({"label":"1 %s-Marker" % Sym.label(symbol), "value":symbol})
	options.append({"label":"Nicht aufladen", "value":""})
	var pay := func(symbol: String) -> void:
		if not symbol.is_empty():
			h.tokens[symbol] -= 1
			card.faceup = true
			g.log_msg("  %s lädt %s auf." % [h.name, card.name])
	g.ask("%s aufladen? · Lege 1 Aktionsmarker ab" % card.name, options, pay, h, "token")


# ---------------------------------------------------------------- Horizon Labs

static func _used(g: GameController) -> Array:
	var result := []
	for h: HeroState in g.heroes:
		if not h.ko and not h.eliminated:
			for card: EquipmentCard in h.equipment:
				if not card.faceup:
					result.append({"label":"%s · %s" % [h.name, card.name], "value":card})
	return result


static func can_share(g: GameController, h: HeroState) -> bool:
	return not faceup(h).is_empty() and not _used(g).is_empty()


static func _share(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var mine := faceup(h).map(func(c: EquipmentCard) -> Dictionary: return {"label":c.name, "value":c})
	var others := _used(g)
	if mine.is_empty() or others.is_empty():
		return
	var give := func(card: EquipmentCard) -> void:
		var charge := func(other: EquipmentCard) -> void:
			spend(g, h, card)
			other.faceup = true
			g.log_msg("  %s ist wieder aufgeladen." % other.name)
		g.ask("Horizon Labs · Welche Ausrüstung lädst du auf?", others, charge, h, "option")
	g.ask("Horizon Labs · Welche eigene Ausrüstung drehst du um?", mine, give, h, "option")
