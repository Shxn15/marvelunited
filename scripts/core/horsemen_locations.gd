extends RefCounted
## Replace the printed tile in place. Pieces, markers, links, blocked spaces
## and the threat still point to the same physical LocationState.


static func register_into(library: EffectLibrary) -> void:
	library.register("pyramid_discard", _discard)
	library.register_action("exchange_location", _exchange_offer, _exchange, "Ort austauschen")
	library.register_action("attack_rider", _attack_offer, _attack, "Reiter angreifen")


static func _discard(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	LocationEffects._choose_hand(g, hero, "Pyramide · 1 Handkarte unter dein Deck", func(i: int):
		g._discard_card(i, hero))


static func _exchange_offer(g: GameController) -> Array:
	for loc: LocationState in g.locations:
		if loc.exchange_after > 0 and g.missions_completed >= loc.exchange_after:
			return [{"kind":"exchange_location", "label":loc.name + " ersetzen", "index":loc.index}]
	return []


static func _exchange(g: GameController, a: Dictionary) -> void:
	var offers := _exchange_offer(g)
	if offers.is_empty():
		return
	var loc: LocationState = g.locations[offers.front().index]
	replace(g, loc)


static func replace(g: GameController, loc: LocationState) -> void:
	var options := []
	for id: String in g.db.locations:
		if not g.locations.any(func(l): return l.id == id):
			options.append({"value":id,"label":g.db.locations[id].name,"art":g.db.locations[id].texture})
	options.append({"value":"","label":"Zurück"})
	g.ask("Welcher Ort ersetzt %s?" % loc.name, options, func(id: String):
		if id.is_empty():
			return
		var other := LocationState.from_dict(g.db.locations[id], loc.index)
		g.log_msg("  %s wird durch %s ersetzt." % [loc.name,other.name])
		for key in ["name","id","slots","start_tokens","texture","model","end_of_turn_text","end_of_turn_effects","exchange_after","mandatory","armor"]:
			loc.set(key, other.get(key))
		loc.slots += loc.extra_slots
		g.cue({"kind":"notice","title":loc.name,"location":loc.index,"message":"Figuren und Marker bleiben an diesem Ort."})
	, g.active_hero(), "option")


static func _attack_offer(g: GameController) -> Array:
	if g.riders and g._pool_has(Sym.ATTACK) and not g.riders.at(g.active_hero().location).is_empty():
		return [{"kind":"attack_rider","symbol":Sym.ATTACK,"label":"Reiter angreifen"}]
	return []


static func _attack(g: GameController, a: Dictionary) -> void:
	if not g.riders or not g._pool_has(Sym.ATTACK):
		return
	var i := int(a.get("location", g.active_hero().location))
	if not HeroActions._action_reaches(g, i, Sym.ATTACK, "attack_rider"):
		return
	var targets := []
	for t: ThreatCard in g.riders.at(i):
		if a.has("id") and a.id != t.id:
			continue
		targets.append({"label":"%s · %d LP" % [t.name,t.remaining_health()], "value":t.id, "art":t.art,
			"location":i, "target":"rider/" + t.id})
	var hit := func(id: String) -> void:
		HeroActions._pay(g, Sym.ATTACK, a.get("use_wild", false))
		var target: Dictionary = g.turn.get("hunter_target",{})
		g.riders.hit(g, id, i, 2 if target.get("id") == id else 1)
	g.ask("Welchen Reiter angreifen?", targets, hit, g.active_hero())
