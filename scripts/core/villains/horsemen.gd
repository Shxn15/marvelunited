extends VillainBehaviour
## A single ring and storyline survive four separately shuffled opponents.
var stages: Array = []
var decks: Array = []
var current := 0
var succeeded := []
var defeated := []
var knocked := 0
var finished := false
var switched := false


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.prelude = self
	g.villain_interval = 2
	g.villain_damageable = false
	var data: Dictionary = g.db.villains[g.villain.id]
	stages = data.riders.duplicate(true)
	for stage: Dictionary in stages:
		var deck := Deck.new()
		for item: Dictionary in data.master_plan:
			if item.id.begins_with(stage.id + "_"):
				deck.put_bottom(MasterPlanCard.from_dict(item))
		deck.shuffle(g.rng)
		for i in (2 if g.heroes.size() == 2 else 1):
			deck.draw()
		decks.append(deck)
	_enter(g)


func _enter(g: GameController) -> void:
	var stage: Dictionary = stages[current]
	g.villain.name = stage.name
	g.villain.texture = stage.back
	g.villain.deck = decks[current]
	g.villain.ko_text = "Zwei K. o. lassen diesen Plan gelingen." if current == 3 else "Ein K. o. lässt diesen Plan gelingen."
	knocked = 0
	g.log_msg("  Reiter %d/4 · %s zieht mit %d Plänen ein." % [current+1,stage.name,g.villain.deck.size()])
	g.cue({"kind":"rider_enter","title":stage.name,"stage":current,"location":g.villain.location,"art":stage.back,"message":goal()})


func goal() -> String:
	return "Verhindert zwei K. o." if current == 3 else "Verhindert drei volle Orte und jedes K. o."


func full(g: GameController) -> int:
	return g.locations.filter(func(l): return l.free_slots() <= 0).size()


func on_villain_turn(_g: GameController) -> void:
	switched = false


func on_knock_out(g: GameController, h: HeroState) -> bool:
	knocked += 1
	# Death alone takes the figure out until the finale and removes tokens.
	if current == 3:
		h.eliminated = true
		for symbol in h.tokens:
			h.tokens[symbol] = 0
		if knocked < 2:
			return true
	switched = true
	_pass_on(g,true)
	return true


func on_villain_turn_end(g: GameController) -> void:
	if switched or finished:
		return
	var won_plot := current < 3 and full(g) >= 3
	if won_plot or g.villain.deck.is_empty():
		_pass_on(g, won_plot)


func crisis_target(g: GameController, loc: LocationState) -> LocationState:
	for k in g.locations.size():
		var tile: LocationState = g.locations[(loc.index + k) % g.locations.size()]
		if tile.free_slots() > 0:
			return tile
	return loc


func location_crisis_amount(_g: GameController, loc: LocationState, amount: int) -> int:
	return mini(amount, maxi(0, loc.free_slots()))


func on_location_crisis(g: GameController, loc: LocationState) -> void:
	loc.blocked_slots = int(g.crisis_tokens.get(loc, 0))


func _pass_on(g: GameController, won_plot: bool) -> void:
	if finished:
		return
	var stage: Dictionary = stages[current]
	if won_plot:
		succeeded.append(stage.id)
	else:
		defeated.append(stage.id)
	g.log_msg("  %s · %s" % [stage.name, "Plan gelungen" if won_plot else "Geschwächt fürs Finale"])
	if current == 3:
		finished = true
		var message := "Vorspiel beendet · %d von 4 Reitern geschwächt." % defeated.size()
		g.game_over = true
		g.phase = GameController.Phase.GAME_OVER
		g.game_over_reason = message
		g._queue.clear()
		g.pending.clear()
		g.log_msg(message)
		g.game_ended.emit(false, message)
	else:
		current += 1
		_enter(g)


func result(g: GameController) -> Dictionary:
	var carry := {}
	for h: HeroState in g.heroes:
		carry[h.id] = h.tokens.duplicate()
	return {"defeated":defeated.duplicate(),"succeeded":succeeded.duplicate(),"tokens":carry}


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	if key != "omen" or finished or g.storyline.is_empty():
		return
	var card: MasterPlanCard = g.storyline.back().card
	var total := 0
	for loc: LocationState in g.locations:
		if loc.has_active_threat() and loc.threat.name == card.name:
			total += 1
	for entry: Dictionary in g.storyline:
		if entry.type == "villain" and not entry.get("facedown",false) and entry.card.name == card.name:
			total += 1
	if current == 3:
		for h: HeroState in g.VillainRules.present(g,g.villain.location):
			g._add_steps([g.damage_hero.bind(h,total)])
	elif card.id.ends_with("_4"):
		for loc: LocationState in g.locations:
			if loc.free_slots() > 0:
				_place(g,loc)
	else:
		for i in total:
			var start := g.villain.location
			for k in g.locations.size():
				var loc: LocationState = g.locations[(start+k)%g.locations.size()]
				if loc.free_slots() > 0:
					_place(g,loc)
					break


func _place(g: GameController, loc: LocationState) -> void:
	if current == 2:
		g.add_crisis(loc)
	else:
		g.place_token(loc.index, Sym.CIVILIAN if current == 0 else Sym.THUG)


func blocks_damage(_g: GameController) -> bool:
	return true


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "K.O. %d/2" % knocked if current == 3 else "VOLLE ORTE %d/3" % full(g)
