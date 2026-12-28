class_name BattlePlans
extends RefCounted
## The twelve Battle Plans of the Commander mode (data/battle_plans.json). The chosen ones hold for
## the whole match and mostly answer a supporting card. The state of a turn lies in CommanderMode.used.

const BUDGET := 2
const KIND := "battle_plan"
const DATA := "res://data/battle_plans.json"
## Plans that ask before the card is used: all its actions and its special effect for something else.
const FORFEITS := ["saving_a_friend", "better_preparation", "power_restoration"]
const PERSONS := {"calling_for_help":Sym.CIVILIAN, "no_time_for_thugs":Sym.THUG}

static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _all


static func cost(ids: Array) -> int:
	return ids.reduce(func(sum: int, id: String) -> int: return sum + (int(all()[id].cost) if all().has(id) else BUDGET + 1), 0)


static func title(id: String) -> String:
	return str(all()[id].name)


static func register_into(library: EffectLibrary) -> void:
	library.register_action(KIND, _offers, _use, "Kampfplan")


# ---------------------------------------------------------------- when a supporting card is played

static func forfeits(g: GameController, c: CommanderMode) -> Array:
	var options := []
	for id: String in FORFEITS:
		if id not in c.plans:
			continue
		if id == "saving_a_friend" and (g.active_hero().hand.size() >= 3 or g.active_hero().deck.is_empty()):
			continue
		if id == "power_restoration" and _facedown(g).is_empty():
			continue
		options.append({"label":"%s · %s" % [title(id), all()[id].short], "value":id})
	return options


static func played(g: GameController, c: CommanderMode, card: HeroCard, forfeit: String) -> void:
	var h := g.active_hero()
	if forfeit.is_empty():
		if not g.turn.entry.get("facedown", false):
			if "heroic_leaning" in c.plans and Sym.HEROIC in card.symbols:
				_extra(g, "heroic_leaning", Sym.HEROIC)
			if "well_armed" in c.plans and Sym.ATTACK in card.symbols:
				_extra(g, "well_armed", Sym.ATTACK)
			if "quick_reactions" in c.plans and Sym.MOVE not in card.symbols:
				_extra(g, "quick_reactions", Sym.MOVE)
	else:
		g.turn["forfeit"] = forfeit
		g.log_msg("  %s · %s verzichtet auf alles, was „%s“ gibt." % [title(forfeit), h.name, card.name])
		match forfeit:
			"saving_a_friend":
				g.log_msg("  %s zieht %d Karte(n)." % [h.name, h.draw_cards(maxi(0, 3 - h.hand.size()))])
			"better_preparation":
				h.tokens[Sym.WILD] += 2
				g.log_msg("  %s erhält 2 Joker-Marker." % h.name)
			"power_restoration":
				g._add_steps([_restore.bind(g, 2)])
	if "high_mobility" in c.plans:
		g._add_steps([_opposite.bind(g)])


## Whether this plan is doing or offering something right now, for the view.
static func works(g: GameController, id: String) -> bool:
	if str(g.pending.get("prompt", "")).begins_with(title(id)):
		return true
	var entry: Dictionary = g.turn.get("entry", {})
	if g.phase != GameController.Phase.HERO_ACTIONS or entry.is_empty():
		return false
	if id in PERSONS or id == "mutual_support":
		return _offers(g).any(func(offer: Dictionary) -> bool: return str(offer.id).begins_with(id))
	if not entry.has("helper") or g.turn.has("forfeit") or entry.get("facedown", false):
		return id == str(g.turn.get("forfeit", ""))
	match id:
		"heroic_leaning":
			return Sym.HEROIC in entry.card.symbols
		"well_armed":
			return Sym.ATTACK in entry.card.symbols
		"quick_reactions":
			return Sym.MOVE not in entry.card.symbols
	return false


static func _extra(g: GameController, id: String, symbol: String) -> void:
	g.turn.pool[symbol] = int(g.turn.pool.get(symbol, 0)) + 1
	g.log_msg("  %s · 1 %s zusätzlich." % [title(id), Sym.label(symbol)])


static func _opposite(g: GameController) -> void:
	var h := g.active_hero()
	var i: int = (h.location + g.locations.size() / 2) % g.locations.size()
	if h.ko or i == g.villain.behaviour.blocked_location(g):
		return
	var go := func(yes: bool) -> void:
		if yes:
			g.move_hero(h, i)
	g.ask("%s · Nach %s ziehen?" % [title("high_mobility"), g.locations[i].name], [
		{"label":"Nach %s" % g.locations[i].name, "value":true}, {"label":"Hier bleiben", "value":false}], go, h, "option")


static func _facedown(g: GameController) -> Array:
	var options := []
	for i in g.storyline.size():
		var entry: Dictionary = g.storyline[i]
		if entry.type == "hero" and entry.get("facedown", false):
			options.append({"label":"#%d · %s" % [i + 1, entry.card.name], "value":i, "card":entry.card, "details":entry.card.describe()})
	return options


static func _restore(g: GameController, left: int) -> void:
	var options := _facedown(g)
	if left <= 0 or options.is_empty():
		return
	options.append({"label":"Fertig", "value":-1})
	var turn := func(i: int) -> void:
		if i >= 0:
			g.storyline[i].erase("facedown")
			g.log_msg("  „%s“ liegt wieder offen." % g.storyline[i].card.name)
			_restore(g, left - 1)
	g.ask("%s · Welche Karte aufdecken?" % title("power_restoration"), options, turn, g.active_hero(), "storyline")


# ---------------------------------------------------------------- during the turn

static func _offers(g: GameController) -> Array:
	var c := g.commander
	if c == null:
		return []
	var offers := []
	var h := g.active_hero()
	var loc: LocationState = g.locations[h.location]
	for id: String in PERSONS:
		if id in c.plans and g.turn.get("entry", {}).has("helper") and not c.used.has(id) and loc.count(PERSONS[id]) > 0:
			offers.append({"kind":KIND, "id":id, "symbol":KIND, "name":title(id), "label":"%s · %s" % [title(id), all()[id].short]})
	if "mutual_support" in c.plans and not c.used.has("mutual_support") and g._pool_has(Sym.HEROIC):
		for target: Variant in [h, loc]:
			if int(g.crisis_tokens.get(target, 0)) > 0:
				offers.append({"kind":KIND, "id":"mutual_support/" + ("hero" if target == h else "place"), "symbol":Sym.HEROIC,
					"name":title("mutual_support"), "label":"%s · 1 Krise bei %s ablegen" % [title("mutual_support"), target.name]})
	return offers


static func _use(g: GameController, action: Dictionary) -> void:
	var id := str(action.get("id", ""))
	if not _offers(g).any(func(offer: Dictionary) -> bool: return offer.id == id):
		return
	var h := g.active_hero()
	var plan := id.get_slice("/", 0)
	g.commander.used[plan] = true
	g.log_msg("  Kampfplan · %s" % title(plan))
	if plan == "mutual_support":
		HeroActions._pay(g, Sym.HEROIC, action.get("use_wild", false))
		g.remove_crisis(h if id.ends_with("/hero") else g.locations[h.location])
	elif PERSONS[plan] == Sym.CIVILIAN:
		g.rescue_civilian(h.location)
	else:
		g.defeat_thug(h.location)


# ---------------------------------------------------------------- when it hurts, and after the villain

## Let the Villain Talk: true when the hero is asked whether to keep the last card.
static func talks(g: GameController, h: HeroState, unavoidable: bool) -> bool:
	var c := g.commander
	if c == null or unavoidable or h.hand.size() != 1 or "let_the_villain_talk" not in c.plans or c.used.has("silent"):
		return false
	if c.used.has("talked"):
		return true
	if g.effective_villain_interval() <= 1:
		return false
	var answer := func(talk: bool) -> void:
		c.used["talked" if talk else "silent"] = true
		if talk:
			g.villain_delay -= 1
			g.log_msg("  %s · %s behält die letzte Karte, der nächste Schurkenzug kommt 1 Karte früher." % [title("let_the_villain_talk"), h.name])
		else:
			g._add_steps([g._discard_for_damage.bind(h)])
	g.ask("%s · Letzte Karte behalten?" % title("let_the_villain_talk"), [
		{"label":"Behalten, Schurke 1 Karte früher", "value":true}, {"label":"Karte ablegen", "value":false}], answer, h, "option")
	return true


## Every damage is asked about on its own.
static func damaged(c: CommanderMode) -> void:
	c.used.erase("talked")
	c.used.erase("silent")


static func villain_done(g: GameController, c: CommanderMode) -> void:
	if "change_of_plan" not in c.plans or c.display.is_empty() or c.deck.is_empty():
		return
	g._add_steps([_exchange.bind(g, c)])


static func _exchange(g: GameController, c: CommanderMode) -> void:
	var swap := func(yes: bool) -> void:
		if yes:
			for card: HeroCard in c.display:
				c.deck.put_bottom(card)
			c.display.clear()
			c._refill()
			g.log_msg("  %s · Neue Helferkarten: %s." % [title("change_of_plan"), ", ".join(c.display.map(func(card: HeroCard) -> String: return card.name))])
	g.ask("%s · Die 2 Helferkarten austauschen?" % title("change_of_plan"), [
		{"label":"Austauschen", "value":true}, {"label":"Behalten", "value":false}], swap, g.heroes[0], "option")
