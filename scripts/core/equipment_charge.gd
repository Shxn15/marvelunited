extends RefCounted
## How used equipment is turned face up again (EquipmentCard.recharge), and the card that works in the
## draw step. Equipment.charge_later recharges through an effect.

## Key in HeroState.guards (cleared at the start of each own turn): thugs defeated before this turn.
const BEFORE := "thugs_before"


static func register_into(library: EffectLibrary) -> void:
	library.register_hook("turn_start", func(g: GameController, h: HeroState) -> void:
		if not h.equipment.is_empty():
			h.guards[BEFORE] = g.defeated_total)
	library.register_hook("before_draw", _at_start)
	library.register_hook("turn_end", _at_end)


static func _at_start(g: GameController, h: HeroState) -> Array:
	var steps := []
	for card: EquipmentCard in h.equipment:
		if not card.faceup and card.recharge == "token":
			steps.append(_offer.bind(g, h, card))
		if card.use == "mjolnir":
			steps.append(_offer_search.bind(g, h, card))
	return steps


static func _at_end(g: GameController, h: HeroState, played: bool) -> void:
	for card: EquipmentCard in h.equipment:
		if card.faceup:
			continue
		var ready: bool = card.use in g.turn.get("charge", [])
		match card.recharge:
			"two_thugs":
				ready = ready or g.defeated_total - int(h.guards.get(BEFORE, g.defeated_total)) >= 2
			"plain_card":
				ready = ready or (played and g.turn.has("card") and not g.turn.card.has_special())
		if ready:
			_charge(g, h, card)


## A knocked out hero: some cards come back.
static func knocked_out(g: GameController, h: HeroState) -> void:
	for card: EquipmentCard in h.equipment:
		if not card.faceup and card.recharge == "ko":
			_charge(g, h, card)


static func _charge(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	card.faceup = true
	g.log_msg("  %s lädt %s auf." % [h.name, card.name])


static func _payable(h: HeroState, card: EquipmentCard) -> Array:
	return Sym.ALL.filter(func(s: String) -> bool: return int(h.tokens.get(s, 0)) > 0 and (card.pay_kinds.is_empty() or s in card.pay_kinds))


static func _offer(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	if h.ko or card.faceup or HeroActions.usable_tokens(g).is_empty():
		return
	var kinds := _payable(h, card)
	var owned := 0
	for symbol: String in kinds:
		owned += int(h.tokens[symbol])
	# The last hand card stays: paying it would be a knock-out.
	if owned < card.pay_tokens or h.hand.size() <= card.pay_cards and card.pay_cards > 0:
		return
	_ask_token(g, h, card, card.pay_tokens)


static func _ask_token(g: GameController, h: HeroState, card: EquipmentCard, left: int) -> void:
	var options := _payable(h, card).map(func(s: String) -> Dictionary: return {"label":"1 %s-Marker" % Sym.label(s), "value":s})
	if left == card.pay_tokens:
		options.append({"label":"Nicht aufladen", "value":""})
	var pay := func(symbol: String) -> void:
		if symbol.is_empty():
			return
		h.tokens[symbol] -= 1
		if left > 1:
			_ask_token(g, h, card, left - 1)
		elif card.pay_cards > 0:
			_ask_card(g, h, card)
		else:
			_charge(g, h, card)
	var what := "Lege %d Aktionsmarker ab" % left if card.pay_cards == 0 else "Lege 1 Angriffsmarker und 1 Handkarte ab"
	g.ask("%s aufladen? · %s" % [card.name, what], options, pay, h, "token")


static func _ask_card(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	var options := []
	for i in h.hand.size():
		options.append({"label":h.hand[i].name, "value":i, "card_index":i, "card":h.hand[i], "details":h.hand[i].describe()})
	g.ask("%s aufladen · Welche Handkarte legst du ab?" % card.name, options, func(i: int) -> void:
		g._discard_card(i, h)
		_charge(g, h, card), h, "option")


# ------------------------------------------------------------------ Draw step

static func _wanted(h: HeroState, card: EquipmentCard) -> HeroCard:
	for c: HeroCard in h.deck.cards:
		if c.name == card.name:
			return c
	return null


static func _offer_search(g: GameController, h: HeroState, card: EquipmentCard) -> void:
	if not card.faceup or h.ko or g.commander != null or g.turn.get("skip_draw", false) \
			or g.locations[h.location].has_passive("no_draw_here") or _wanted(h, card) == null:
		return
	g.ask("%s verwenden? · Statt zu ziehen nimmst du eine Karte „%s“ aus dem Deck." % [card.name, card.name],
		[{"label":"Ja", "value":true}, {"label":"Nein", "value":false}], func(yes: bool) -> void:
			if yes:
				g.turn["searches"] = card, h)


## Instead of the first card of the draw step; true when it was replaced.
static func search(g: GameController, h: HeroState) -> bool:
	var card: EquipmentCard = g.turn.get("searches")
	var found := _wanted(h, card) if card != null else null
	if found == null:
		return false
	Equipment.spend(g, h, card)
	h.deck.cards.erase(found)
	h.hand.append(found)
	g._shuffle(h.deck.cards)
	g.log_msg("  %s nimmt „%s“ auf die Hand und mischt das Deck." % [h.name, found.name])
	return true
