extends VillainBehaviour
## A rider's card stays on its tile. Only the pawn moves and takes hits.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const ORDER := ["famine", "war", "pestilence", "death"]
const REWARD := [Sym.HEROIC, Sym.ATTACK, Sym.MOVE, Sym.WILD]
var pawns := {}
var weak := {}
var cards := {}
var survival := 0
var damaged := false
var in_turn := false
var unleashed := false
var sequence: Array = []
var opening := 0


func prepare_hand(_g: GameController, _h: HeroState, count: int) -> void:
	# The bonus allocation must finish before anyone sees a starting card.
	opening = count


func before_shuffle(g: GameController) -> void:
	var successes: Array = g.scenario.get("horsemen_result", {}).get("succeeded", [])
	var deck := g.villain.deck
	for card: MasterPlanCard in deck.cards.duplicate():
		if card.id.begins_with("unleashed_") and card.id.trim_prefix("unleashed_") not in successes:
			deck.cards.erase(card)


func setup(g: GameController, threats: Array, _start: int) -> void:
	g.riders = self
	var data: Dictionary = g.db.villains[g.villain.id]
	var past: Dictionary = g.scenario.get("horsemen_result", {})
	var defeated: Array = past.get("defeated", [])
	for side: Dictionary in data.weakened:
		weak[side.id] = side
	var pile := threats.duplicate()
	for loc: LocationState in g.locations:
		loc.threat = null
		if loc.index in [0,3]:
			continue
		var t: ThreatCard = pile.pop_back()
		_place(loc, ThreatCard.from_dict(weak[t.id]) if t.id in defeated else t)
	for h: HeroState in g.heroes:
		var carry: Dictionary = past.get("tokens", {}).get(h.id, {})
		for sym in Sym.ALL:
			h.tokens[sym] = int(carry.get(sym, 0))
	for i in ORDER.size():
		if ORDER[i] in defeated:
			g._add_steps([_bonus.bind(g, i)])
	g._add_steps([_hands.bind(g)])


func _bonus(g: GameController, index: int) -> void:
	var symbol: String = REWARD[index]
	var choices := []
	for h: HeroState in g.heroes:
		choices.append({"label":h.name, "value":h, "hero_id":h.id})
	var give := func(h: HeroState) -> void:
		h.tokens[symbol] += 1
		g.log_msg("  %s erhält 1 × %s." % [h.name, Sym.label(symbol)])
	g.ask("%s besiegt · Wer erhält 1 × %s?" % [ORDER[index].capitalize(), Sym.label(symbol)], choices, give, null, "hero")


func _hands(g: GameController) -> void:
	for h: HeroState in g.heroes:
		h.draw_cards(opening)
		if g.solo_mode():
			break


func _place(loc: LocationState, t: ThreatCard) -> void:
	loc.threat = t
	cards[t.id] = t
	pawns[t.id] = loc.index


func at(index: int) -> Array:
	var result := []
	for id in ORDER:
		if pawns.get(id, -1) == index and cards[id].is_active():
			result.append(cards[id])
	return result


func hit(g: GameController, id: String, tile: int, amount: int) -> void:
	if pawns.get(id, -1) != tile or not cards.has(id) or amount < 1:
		return
	var t: ThreatCard = cards[id]
	if not t.is_active():
		return
	HeroEffects.note_hit(g, "rider/" + id)
	for i in amount:
		if t.contribute(Sym.ATTACK):
			break
	g.cue({"kind":"henchman_hit","location":tile,"health":t.remaining_health(),"hero":g.active_hero().index,"cleared":t.cleared,"moving":true,"id":id})
	g.log_msg("  %s · noch %d LP." % [t.name,t.remaining_health()])
	if t.cleared:
		defeat(g, t)


func defeat(g: GameController, t: ThreatCard, credit := true) -> void:
	if not pawns.has(t.id) or cards.get(t.id) != t:
		return
	pawns.erase(t.id)
	t.cleared = true
	for loc: LocationState in g.locations:
		if loc.threat == t:
			if credit:
				g._threat_cleared(loc)
			else:
				g.crisis_tokens.erase(t)
				g.log_msg("  %s ist besiegt (ohne Missionsfortschritt)." % t.name)
			loc.threat = null
			return


func on_villain_turn(_g: GameController) -> void:
	in_turn = true
	damaged = false


func revealed(card: MasterPlanCard) -> void:
	sequence = card.order.duplicate()
	unleashed = card.id.begins_with("unleashed_")
	if unleashed:
		in_turn = true


func on_villain_turn_end(g: GameController) -> void:
	in_turn = false
	if damaged:
		g.advance_plot(1)
	damaged = false
	if unleashed and not g.game_over:
		unleashed = false
		g._add_steps([g._villain_turn])


func on_knock_out(g: GameController, _h: HeroState) -> bool:
	g.advance_plot(1)
	return true


func on_mission(g: GameController) -> void:
	_advance(g, 2)


func blocks_damage(g: GameController) -> bool:
	return g.missions_completed < 2


func redirect_villain_damage(g: GameController, amount: int) -> bool:
	_advance(g, amount)
	return true


func _advance(g: GameController, amount: int) -> void:
	if g.game_over:
		return
	survival += amount
	g.log_msg("  Überleben +%d · %d zu %d." % [amount,survival,g.villain.plot_value])
	if g.missions_completed >= 2 and survival > g.villain.plot_value:
		g._win("Überleben überholt die Apokalypse · %d zu %d!" % [survival,g.villain.plot_value])


func movement_target(_g: GameController, _card: MasterPlanCard) -> int:
	return 0


func ordered_bam(g: GameController) -> void:
	var count := 0
	for id in sequence:
		if int(pawns.get(id, -1)) >= 0:
			g._add_steps([_activate.bind(g, id)])
			count += 1
			if count == 2:
				break


func _activate(g: GameController, id: String) -> void:
	# -1: out of play with a hero.
	if int(pawns.get(id, -1)) < 0:
		return
	var t: ThreatCard = cards[id]
	if VillainTurn.stunned(g,t):
		g.log_msg("  %s ist betäubt." % t.name)
		return
	g.cue({"kind":"effect","title":t.name,"location":pawns[id],"message":t.text,"art":t.art,"trigger":"bam"})
	g.queue_effects(t.effects, {"threat":t,"location":pawns[id]})


func bam_targets(g: GameController) -> Array:
	var targets: Array = []
	for i: int in [g.villain.location] + g.neighbors(g.villain.location):
		targets.append_array(BamHits.only(g.VillainRules.present(g, i)))
	return targets


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"strike":
			_area(g, g.villain.location, false)
		"abduct":
			var targets := []
			for h: HeroState in g.VillainRules.present(g, g.villain.location):
				targets.append({"value":h,"label":h.name})
			var move := func(h: HeroState) -> void:
				if g.villain.location != 0:
					g._arrive(0,0,1,"Zur Pyramide")
				if h:
					g.move_hero(h, 0)
					g._add_steps([g.damage_hero.bind(h, 2)])
			if targets.is_empty():
				move.call(null)
			else:
				g.ask("Wer wird zur Pyramide verschleppt?", targets, move, null, "hero", ChoiceSpots.harm())
		"calling":
			_call_all(g)
		"famine", "war", "pestilence", "death":
			if pawns.has(key):
				_ride(g, key)
		_:
			if key.begins_with("unleashed_"):
				_unleash(g, key.trim_prefix("unleashed_"), ctx)


func _call_all(g: GameController) -> void:
	var n := g.locations.size()
	var closest := 100
	var start := 0
	for k in n:
		var index := (g.villain.location + k) % n
		var loc: LocationState = g.locations[index]
		if loc.has_active_threat() and mini(k,n-k) < closest:
			closest = mini(k,n-k)
			start = index
	for k in n:
		var loc: LocationState = g.locations[(start + k) % n]
		if loc.has_active_threat() and pawns.has(loc.threat.id):
			g._add_steps([_activate.bind(g,loc.threat.id)])
	g._add_steps([_resurrect.bind(g)])


func _resurrect(g: GameController, chosen := "") -> void:
	var down := ORDER.filter(func(id): return not pawns.has(id) and (chosen.is_empty() or id == chosen))
	if down.is_empty():
		return
	var n := g.locations.size()
	for k in range(1,n+1):
		var loc: LocationState = g.locations[(g.villain.location + k) % n]
		if not loc.has_active_threat():
			var id: String = down[g.rng.randi_range(0,down.size()-1)] if chosen.is_empty() else chosen
			_place(loc,ThreatCard.from_dict(weak[id]))
			g.log_msg("  %s kehrt in %s zurück." % [loc.threat.name,loc.name])
			g.cue({"kind":"notice","location":loc.index,"title":loc.threat.name,"message":"Zurück in " + loc.name})
			return


func _ride(g: GameController, id: String) -> void:
	var weakened: bool = cards[id].art == weak[id].art
	var source: int = pawns[id]
	var token := Sym.THUG if id == "war" else Sym.CIVILIAN
	var matches := func(loc: LocationState) -> bool:
		if id == "death":
			return not g.VillainRules.present(g, loc.index).is_empty()
		if id == "pestilence":
			return loc.tokens.is_empty()
		return loc.count(token) > 0
	var steps := g.VillainRules.next_location(g,source,matches)
	var dest := (source + steps) % g.locations.size()
	pawns[id] = dest
	g.log_msg("  %s → %s." % [cards[id].name,g.locations[dest].name])
	g.cue({"kind":"rider_move","id":id,"from":source,"steps":steps,"location":dest,"title":cards[id].name,"message":g.locations[dest].name})
	if id == "pestilence":
		_area(g,dest,not weakened)
	elif id == "death":
		g._add_steps([_single.bind(g,dest,2,not weakened)])
	else:
		g._add_steps([_single.bind(g,dest,1,false)])
		for loc: LocationState in g.locations:
			var amount := loc.count(token)
			for i in (mini(1, amount) if weakened else amount):
				g._add_steps([_single.bind(g,loc.index,1,false)])


func _area(g: GameController, at_index: int, everyone: bool) -> void:
	for delta in [0,1,-1]:
		var place := posmod(at_index + int(delta),g.locations.size())
		if everyone:
			Kit.damage(g, g.VillainRules.present(g, place), 1)
		else:
			g._add_steps([_single.bind(g,place,1,false)])


func _single(g: GameController, tile: int, amount: int, unavoidable: bool) -> void:
	var targets := []
	for h: HeroState in g.heroes_at(tile):
		if not h.ko and not h.eliminated and (unavoidable or not g.protected_from_plan(h)):
			targets.append({"label":h.name,"value":h})
	var damage := func(h: HeroState) -> void:
		if unavoidable:
			HeroDamage._deal_hero_damage(g,h,amount,true)
		else:
			g.damage_hero(h,amount)
	g.ask("%s · Wer erleidet %d Schaden?" % [g.locations[tile].name,amount],targets,damage,null,"hero",ChoiceSpots.harm())


func _unleash(g: GameController, id: String, _ctx: Dictionary) -> void:
	if pawns.has(id):
		_activate(g,id)
	else:
		_resurrect(g,id)
