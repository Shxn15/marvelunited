extends SceneTree
## Exercise every printed special slot (including copies), every plan through the
## reveal queue, and each threat trigger in its own match. Scenario-specific
## tests check the actual outcomes and the replay test guards sequencing.
var db := ContentDB.new()
var original: Dictionary
var library := EffectLibrary.new()
var heroes := 0
var plans := 0
var threats := 0


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	for id in db.heroes:
		for c in HeroState.from_dict(db.heroes[id],0).deck.cards:
			assert(ResourceLoader.exists(c.art), c.id)
			assert(c.has_special() == (not c.special_text.is_empty()), c.id)
			if c.has_special():
				_ops(c.special_effects)
				_hero(id,c)
				heroes += 1
	for id in db.villains:
		var v: Dictionary = db.villains[id]
		_ops(v.get("bam",{}).get("effects",[]))
		_ops(v.get("overflow",{}).get("effects",[]))
		for data in v.master_plan:
			_plan(id,MasterPlanCard.from_dict(data))
			plans += 1
		for data in v.get("threats",[]):
			_threat(id,ThreatCard.from_dict(data))
			threats += 1
	print("EFFECT_COVERAGE_OK · %d hero slots · %d master plans · %d threats" % [heroes,plans,threats])
	quit()


func _ops(effects: Array) -> void:
	for e in effects:
		assert(library.has_op(e.op), e.op)
		_ops(e.get("if_none",[]))


func _fresh(foe: String, lead := "iron_man", partner := "") -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":foe,"training":true,"heroes":[lead,partner if not partner.is_empty() else "hulk" if lead != "hulk" else "thor"]}, true)
	var g := GameController.new()
	g.setup(db, 16)
	_finish(g)
	return g


func _finish(g: GameController) -> void:
	for i in 200:
		if g.game_over:
			return
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		elif not g._queue.is_empty():
			g.process()
		else:
			return
	assert(false, "Non-terminating effect: " + g.villain.id)


func _hero(id: String, card: HeroCard) -> void:
	var first: Dictionary = card.special_effects.front()
	var g := _fresh("ultron",id,str(first.get("partner","")))
	var h := g.active_hero()
	h.location = 0
	# Throw Clumsily needs a second hero at the same location.
	if first.op in ["clumsy_throw","bond"]:
		g.heroes[1].location = 0
	g.villain.location = 0
	g.villain_damageable = true
	for loc in g.locations:
		loc.tokens = [Sym.THUG,Sym.CIVILIAN]
		loc.threat = ThreatCard.from_dict({"id":"fixture","requirements":{Sym.HEROIC:3}})
	# A personal swap target, a plan and a previous printed attack for sharing.
	g.storyline = [{"type":"hero","hero":h,"card":h.hand.pop_front()},
		{"type":"villain","card":g.villain.deck.draw()},
		{"type":"hero","hero":g.heroes[1],"card":g.heroes[1].hand.pop_front()}]
	if first.op == "darkforce_channelling":
		g.locations[0].threat = ThreatCard.from_dict({"id":"henchman","name":"Fixture","henchman":true,"health":4})
	elif first.op == "maximum_firepower":
		h.tokens[Sym.MOVE] = 1
	elif first.op == "strike_target":
		g.target_tokens[g.villain] = 1
	h.hand[0] = card
	g.perform({"kind":"play","index":0})
	assert(g.turn.card == card, card.id)
	if not g.turn.special_used:
		assert(g.special_unavailable_reason().is_empty(), card.id)
		g.perform({"kind":"special"})
	_finish(g)
	assert(g.game_over or g.turn.get("special_used",false) or g.turn.get("card") != card, card.id)
	g.abandon()


func _plan(id: String, card: MasterPlanCard) -> void:
	assert(ResourceLoader.exists(card.art),card.id)
	_ops(card.special_effects)
	var g := _fresh(id)
	if g.hunting():
		for unit: VillainCompanion in g.sentinels.units:
			g.sentinels.hit(g, unit, unit.health)
		g.villain.behaviour.after_hero_turn(g, g.active_hero())
	var deck := g.villain.deck.cards
	for c in deck:
		if c.id == card.id:
			deck.erase(c)
			break
	deck.push_front(card)
	g._add_steps([g._villain_turn])
	_finish(g)
	assert(g.storyline.any(func(e): return e.get("card") == card) or g.game_over,card.id)
	g.abandon()


func _threat(id: String, t: ThreatCard) -> void:
	assert(ResourceLoader.exists(t.art),t.id)
	_ops(t.effects)
	if t.effects.is_empty():
		return
	var g := _fresh(id)
	var tile: LocationState = g.locations[0]
	tile.hidden_threat = null
	tile.threat = t
	g.active_hero().location = tile.index
	g._add_steps([g._trigger_threat.bind(tile)])
	_finish(g)
	g.abandon()
