extends SceneTree
## Tests every newly added card image, all fifteen special cards and the action dock.
var db := ContentDB.new()

func _initialize() -> void:
	run.call_deferred()

func fixture(id: String, number: int) -> GameController:
	var g := GameController.new()
	g.db = db
	g.effects = EffectLibrary.new()
	g.villain = VillainState.new()
	g.villain.name = "Ultron"
	g.villain.location = 5
	g.villain.deck = Deck.new()
	g.villain_damageable = true
	for i in 6:
		var loc := LocationState.new()
		loc.index = i
		loc.name = "Testort %d" % i
		g.locations.append(loc)
	var hero := HeroState.from_dict(db.heroes[id], 0)
	var other := HeroState.from_dict(db.heroes["iron_man"], 1)
	other.draw_cards(3)
	g.heroes = [hero, other]
	var c: HeroCard = hero.deck.cards[number - 1]
	hero.deck.cards.erase(c)
	hero.hand.append(c)
	hero.draw_cards(2)
	g.phase = GameController.Phase.HERO_PLAY
	return g

func choose_value(g: GameController, value) -> void:
	for i in g.pending.options.size():
		if g.pending.options[i].value == value:
			g.resolve_choice(i)
			return
	assert(false, "Expected choice: %s" % str(value))

func run() -> void:
	db.load_all()
	var ids := ["captain_america", "captain_marvel", "hulk", "ant_man", "wasp"]
	for id in ids:
		var h := HeroState.from_dict(db.heroes[id], 0)
		assert(h.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id + " portrait")
		for c in h.deck.cards:
			assert(ActionArt.front(c) != null, c.id + " image")
		for n in range(10, 13):
			test_special(id, n)
	print("NEW_HEROES_TEST_OK")
	quit()

func test_special(id: String, n: int) -> void:
	var g := fixture(id, n)
	var h := g.active_hero()
	var ally: HeroState = g.heroes[1]
	var prior: HeroCard
	if id == "captain_marvel":
		g.locations[1].tokens = [Sym.THUG, Sym.THUG]
	elif id == "hulk":
		g.locations[0].tokens = [Sym.THUG, Sym.THUG, Sym.CIVILIAN]
	elif id == "ant_man" and n == 10:
		g.villain.location = 1
	elif id == "ant_man" and n == 12:
		prior = h.deck.draw()
		g.storyline.append({"type":"hero", "hero":h, "card":prior})
	elif id == "wasp" and n == 11:
		g.locations[4].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	assert(g.turn.card.has_special(), id)
	assert(g.special_unavailable_reason().is_empty(), id)
	var dock := ActionDock.new()
	root.add_child(dock)
	dock.build(g)
	dock.refresh()
	assert(dock._buttons.has("special"), id)
	assert(not dock._buttons.special.disabled, id)
	dock._buttons.special.pressed.emit()
	match id:
		"captain_america":
			assert(ally.tokens[Sym.WILD] == 1)
		"captain_marvel":
			# Both adjacent locations are legal: thugs at 1, attackable Ultron at 5.
			assert(g.pending.get("kind") == "location")
			assert(g.pending.options.size() == 2)
			var health_before := g.villain.health
			choose_value(g, 1)
			assert(g.locations[1].tokens.is_empty())
			assert(g.villain.health == health_before)
		"hulk":
			assert(g.locations[0].tokens.is_empty())
			assert(g.pending.kind == "discard")
			g.resolve_choice(0)
			assert(ally.hand.size() == 2)
		"ant_man":
			match n:
				10:
					choose_value(g, 1)
					assert(h.location == 1 and g.villain.health == 7)
				11:
					assert(h.invulnerable)
					var count := h.hand.size()
					g.damage_hero(h, 1)
					g.process()
					assert(h.hand.size() == count)
				12:
					assert(g.turn.card == prior)
					assert(g.storyline.back().card == prior)
		"wasp":
			match n:
				10:
					choose_value(g, 3)
					choose_value(g, true)
					assert(h.location == 3 and ally.location == 3)
				11:
					choose_value(g, 4)
					assert(h.location == 4 and g.locations[4].tokens.is_empty())
				12:
					assert(h.invulnerable)
	assert(g.pending.is_empty(), id)
	assert(not g.is_busy(), id)
	g.abandon()
	dock.free()
	print("SPECIAL_OK ", id, " ", n)
