class_name SuperHeroCards
extends RefCounted
## The eight Super Hero cards (data/super_cards.json, "hero") of the Super Villain mode. Each belongs to
## one hero (SuperVillain.hero_cards), waits for its moment and leaves the game when it is played.

const VillainRules := preload("res://scripts/core/villain_rules.gd")
const ARRIVALS := ["thwart_the_plan", "get_ready", "strategic_retreat"]


static func register_into(library: EffectLibrary) -> void:
	library.register_guard("super_rescue", "cover", 95, _rescue, _offer_rescue)
	library.register_guard("super_shake", "dodge", 95, _shake, _offer_shake)
	library.register_hook("villain_ends_move", _arrived)
	library.register_hook("villain_turn_end", _calm)


## Whether this hero may play the card now.
static func ready(g: GameController, h: HeroState, id: String) -> bool:
	var s := g.super_villain
	return s != null and not h.ko and not h.eliminated and h.index not in s.heroes_spent and id in s.hero_cards.get(h.index, [])


static func _take(g: GameController, h: HeroState, id: String) -> void:
	g.super_villain.hero_cards[h.index].erase(id)
	g.super_villain.heroes_spent.append(h.index)
	g.log_msg("  [color=#84dfff]Super Hero · %s[/color] · %s" % [h.name, SuperVillain.title(id)])
	g.cue({"kind":"notice", "title":SuperVillain.title(id), "message":"%s · %s" % [h.name, SuperVillain.card(id).text], "art":str(SuperVillain.card(id).art), "stage":"HELDENKARTE"})


## Asks the owner; `use` runs with a yes, `leave` with a no.
static func _ask(g: GameController, h: HeroState, id: String, question: String, use: Callable, leave := Callable()) -> void:
	var answer := func(yes: bool) -> void:
		if yes:
			_take(g, h, id)
			use.call()
		elif leave.is_valid():
			leave.call()
	g.ask("%s · %s" % [SuperVillain.title(id), question], [{"label":"Karte ausspielen", "value":true, "details":str(SuperVillain.card(id).text)}, {"label":"Aufheben", "value":false}], answer, h, "option")


static func _rescuer(g: GameController, h: HeroState) -> HeroState:
	for other: HeroState in g.heroes:
		if other != h and ready(g, other, "to_the_rescue"):
			return other
	return null


static func _rescue(g: GameController, h: HeroState, amount: int) -> bool:
	if g.phase != GameController.Phase.VILLAIN or _rescuer(g, h) == null:
		return false
	g._add_steps([g._guard_step.bind(h, amount, "super_rescue")])
	return true


static func _offer_rescue(g: GameController, h: HeroState, amount: int) -> void:
	var other := _rescuer(g, h)
	var plain := func() -> void: HeroDamage._apply_hero_damage(g, h, amount)
	if other == null or h.ko:
		plain.call()
		return
	_ask(g, other, "to_the_rescue", "%s soll %d Schaden erleiden. Übernimmst du?" % [h.name, amount], func() -> void:
		other.tokens[Sym.HEROIC] += 1
		HeroDamage._apply_hero_damage(g, other, amount), plain)


static func _shake(g: GameController, h: HeroState, amount: int) -> bool:
	if g.phase != GameController.Phase.VILLAIN or not ready(g, h, "shake_it_off"):
		return false
	g._add_steps([g._guard_step.bind(h, amount, "super_shake")])
	return true


static func _offer_shake(g: GameController, h: HeroState, amount: int) -> void:
	if h.ko:
		return
	_ask(g, h, "shake_it_off", "%d Schaden für %s. Bis zu 2 ignorieren?" % [amount, h.name], func() -> void:
		g.log_msg("  %s ignoriert %d Schaden." % [h.name, mini(amount, 2)])
		HeroDamage.reduced(g, h, amount - 2, "super_shake"), func() -> void: HeroDamage.reduced(g, h, amount, "super_shake"))


static func _arrived(g: GameController, destination: int) -> void:
	if g.super_villain == null:
		return
	for h: HeroState in VillainRules.present(g, destination):
		for id: String in ARRIVALS:
			if ready(g, h, id):
				g._add_steps([_offer_arrival.bind(g, h, id, destination)])


static func _offer_arrival(g: GameController, h: HeroState, id: String, destination: int) -> void:
	if not ready(g, h, id) or h.location != destination:
		return
	match id:
		"get_ready":
			_ask(g, h, id, "%s nimmt 1 Joker-Marker?" % h.name, func() -> void: h.tokens[Sym.WILD] += 1)
		"strategic_retreat":
			_ask(g, h, id, "%s zieht an einen anderen Ort?" % h.name, func() -> void:
				var places := HeroEffects._destinations(g, h)
				g.ask("Strategic Retreat · Wohin?", places, func(i: int) -> void: g.move_hero(h, i), h, "location", ChoiceSpots.move()))
		"thwart_the_plan":
			_ask(g, h, id, "Die Masterpläne auf der Hand von %s ansehen?" % g.villain.name, _thwart.bind(g, h))


static func _thwart(g: GameController, h: HeroState) -> void:
	var s := g.super_villain
	var options := []
	for i in s.hand.size():
		options.append({"label":"%s unter das Deck" % s.hand[i].name, "value":i, "art":s.hand[i].art, "details":s.hand[i].describe()})
	options.append({"label":"Alles lassen", "value":-1})
	var lay := func(i: int) -> void:
		if i >= 0:
			g.villain.deck.put_bottom(s.hand.pop_at(i))
			s._draw(g)
			g.log_msg("  %s muss einen Masterplan tauschen." % g.villain.name)
	g.ask("Thwart the Plan · Die Hand von %s" % g.villain.name, options, lay, h, "masterplan")


static func _calm(g: GameController) -> void:
	for h: HeroState in g.heroes:
		var loc: LocationState = g.locations[h.location]
		if ready(g, h, "eye_of_the_hurricane") and loc.count(Sym.CIVILIAN) == 0 and loc.count(Sym.THUG) == 0 and not h.deck.is_empty():
			g._add_steps([_ask.bind(g, h, "eye_of_the_hurricane", "%s zieht 1 Karte?" % h.name, func() -> void: h.draw_cards(1))])


## Taking You With Me; the owner is down already.
static func knocked_out(g: GameController, h: HeroState) -> void:
	var id := "taking_you_with_me"
	var s := g.super_villain
	if h.index in s.heroes_spent or id not in s.hero_cards.get(h.index, []):
		return
	g._add_steps([_ask.bind(g, h, id, "Der nächste Schurkenzug kommt 1 Karte später?", func() -> void: g.villain_delay += 1)])


## Crowd Control: true when a hero here is asked first; `overflow` runs unless the card is played.
static func holds_crowd(g: GameController, index: int, overflow: Callable) -> bool:
	for h: HeroState in g.heroes_at(index):
		if ready(g, h, "crowd_control"):
			g._add_steps([_ask.bind(g, h, "crowd_control", "Überlauf in %s aufhalten?" % g.locations[index].name,
				func() -> void: g.log_msg("  Der Überlauf wird aufgehalten."), overflow)])
			return true
	return false
