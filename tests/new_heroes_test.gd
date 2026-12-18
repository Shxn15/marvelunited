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
	test_batch()
	test_venom_hero()
	test_uploaded_heroes()
	test_last_three()
	test_batch_two_initial()
	test_batch_two_turn_effects()
	test_plan_heroes()
	test_protection_heroes()
	test_magic_heroes()
	test_nebula()
	test_remote_heroes()
	test_marksman_heroes()
	test_director_duck()
	test_moon_spider()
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

func test_batch() -> void:
	for id in ["beta_ray_bill", "black_panther", "groot", "rocket", "gamora", "star_lord", "thor", "valkyrie", "ghost_spider", "korg", "shuri", "miles_morales", "spider_man", "spider_ham", "winter_soldier"]:
		var h := HeroState.from_dict(db.heroes[id], 0)
		assert(h.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for c in h.deck.cards:
			assert(ResourceLoader.exists(c.art), c.id)
			assert(ActionArt.front(c) != null, c.id)
			for e in c.special_effects:
				assert(EffectLibrary.new().has_op(e.op), c.id)
	var g := fixture("beta_ray_bill", 10)
	g.perform({"kind":"play","index":0})
	var hand_before := g.active_hero().hand.size()
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == 2)
	assert(g.active_hero().hand.size() == hand_before + 1)
	g.abandon()
	g = fixture("black_panther", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == 1 and g.remaining(Sym.HEROIC) == 1)
	g.abandon()
	g = fixture("groot", 1)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 1)
	assert(g.heroes[1].location == 1)
	g.abandon()
	g = fixture("groot", 4)
	g.perform({"kind":"play","index":0})
	hand_before = g.active_hero().hand.size()
	var other_before: int = g.heroes[1].hand.size()
	g.perform({"kind":"special"})
	assert(g.active_hero().hand.size() == hand_before + 1 and g.heroes[1].hand.size() == other_before + 1)
	g.abandon()
	g = fixture("groot", 10)
	g.heroes[1].location = 1
	g.locations[0].tokens = [Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[0].tokens.is_empty() and g.locations[1].tokens.is_empty())
	g.abandon()
	g = fixture("rocket", 10)
	g.active_hero().tokens[Sym.ATTACK] = 1
	g.locations[0].tokens = [Sym.THUG, Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.remaining(Sym.ATTACK) == 2)
	g.perform({"kind":"attack_thug"})
	assert(g.remaining(Sym.ATTACK) == 1 and g.active_hero().tokens[Sym.ATTACK] == 0)
	g.perform({"kind":"attack_thug"})
	assert(g.remaining(Sym.ATTACK) == 0 and g.locations[0].tokens.is_empty())
	g.abandon()
	g = fixture("rocket", 11)
	g.active_hero().tokens[Sym.MOVE] = 2
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	choose_value(g, Sym.MOVE)
	choose_value(g, "")
	assert(g.active_hero().tokens[Sym.MOVE] == 1 and g.active_hero().tokens[Sym.WILD] == 1)
	g.abandon()

	g = fixture("gamora", 10)
	g.active_hero().tokens[Sym.ATTACK] = 1
	g.locations[0].tokens = [Sym.THUG, Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"attack_thug"})
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == 1)
	g.perform({"kind":"attack_thug"})
	assert(g.locations[0].tokens.is_empty())
	g.abandon()
	g = fixture("star_lord", 9)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, Sym.ATTACK)
	assert(g.heroes[1].tokens[Sym.ATTACK] == 1)
	g.abandon()
	g = fixture("thor", 10)
	g.villain.location = 0
	var health_before := g.villain.health
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.villain.health == health_before - 3)
	g.abandon()
	g = fixture("valkyrie", 8)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 3)
	assert(g.active_hero().location == 3)
	g.abandon()

	g = fixture("ghost_spider", 11)
	var ta := ThreatCard.from_dict(db.villains["ultron"].threats[0])
	var tb := ThreatCard.from_dict(db.villains["ultron"].threats[1])
	g.locations[0].threat = ta
	g.locations[1].threat = tb
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 0)
	assert(g.locations[0].threat == tb and g.locations[1].threat == ta)
	g.abandon()
	g = fixture("ghost_spider", 12)
	g.locations[0].tokens = [Sym.THUG, Sym.THUG, Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[0].tokens == [Sym.CIVILIAN])
	g.abandon()
	g = fixture("korg", 10)
	g.locations[0].tokens = [Sym.THUG, Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.villain.location = 4
	g.locations[5].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.locations[1].tokens.is_empty() and g.locations[5].tokens.is_empty())
	assert(g.locations[0].tokens.size() == 2)
	g.abandon()
	g = fixture("shuri", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, g.active_hero())
	choose_value(g, 1)
	assert(g.active_hero().tokens[Sym.WILD] == 1 and g.active_hero().hand.size() == 3)
	g.abandon()
	g = fixture("miles_morales", 12)
	g.villain.location = 0
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.effective_villain_interval() == g.villain_interval + 1)
	g.abandon()

	g = fixture("spider_man", 10)
	g.locations[0].tokens = [Sym.THUG, Sym.THUG, Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[0].tokens.is_empty() and g.active_hero().tokens[Sym.HEROIC] == 3)
	g.abandon()
	g = fixture("spider_man", 11)
	g.locations[0].tokens = [Sym.CIVILIAN, Sym.CIVILIAN, Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 2)
	assert(g.locations[0].tokens.size() == 1 and g.active_hero().tokens[Sym.ATTACK] == 2)
	g.abandon()
	g = fixture("spider_ham", 11)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	g.damage_hero(g.active_hero(), 5)
	g.process()
	g.resolve_choice(0)
	assert(g.active_hero().hand.size() == 1 and not g.active_hero().ko)
	g.abandon()
	g = fixture("spider_ham", 10)
	g.villain.location = 0
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	g.perform({"kind":"end_turn","use_location":false})
	assert(g.skip_villain_move)
	var master := MasterPlanCard.new()
	master.move = 2
	g._villain_move(master)
	assert(g.villain.location == 0 and not g.skip_villain_move)
	g.abandon()
	g = fixture("spider_ham", 12)
	g.villain.location = 4
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 3)
	assert(g.locations[3].tokens.is_empty())
	g.abandon()
	g = fixture("winter_soldier", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().tokens[Sym.ATTACK] == 2)
	g.abandon()


func test_venom_hero() -> void:
	assert(db.villains.has("venom") and db.heroes.has("venom_hero"))
	var h := HeroState.from_dict(db.heroes["venom_hero"], 0)
	assert(h.deck.size() == 12)
	assert(TableStyle.portrait(h.id) != null)
	for card in h.deck.cards:
		assert(ResourceLoader.exists(card.art), card.id)
		assert(ActionArt.front(card) != null, card.id)
		for effect in card.special_effects:
			assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("venom_hero", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 1)
	assert(g.active_hero().hand.size() == 3)
	g.abandon()
	g = fixture("venom_hero", 11)
	g.perform({"kind":"play","index":0})
	var move_before := g.remaining(Sym.MOVE)
	var attack_before := g.remaining(Sym.ATTACK)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.MOVE) == move_before + 1)
	assert(g.remaining(Sym.ATTACK) == attack_before + 1)
	g.abandon()
	g = fixture("venom_hero", 12)
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 3)
	assert(g.active_hero().location == 3 and g.locations[3].tokens.is_empty())
	g.abandon()


func test_uploaded_heroes() -> void:
	for id in ["drax", "falcon", "iron_fist", "shang_chi", "she_hulk", "nova"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			assert(ActionArt.front(card) != null, card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("drax", 10)
	g.locations[2].tokens = [Sym.THUG]
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().location == 2 and g.locations[2].tokens.is_empty())
	assert(g.locations[3].tokens.size() == 1)
	g.abandon()
	g = fixture("falcon", 10)
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 3)
	assert(g.active_hero().location == 3 and g.locations[3].tokens.is_empty())
	g.abandon()
	g = fixture("iron_fist", 10)
	g.locations[0].tokens = [Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.villain.location = 3
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, {"location":0,"kind":"thug"})
	assert(g.locations[0].tokens.is_empty() and g.locations[1].tokens.is_empty())
	g.abandon()
	g = fixture("shang_chi", 10)
	var previous := HeroCard.from_dict({"id":"prior_attack","symbols":["attack","attack"]}, "iron_man")
	g.storyline.append({"type":"hero","hero":g.heroes[1],"card":previous})
	g.perform({"kind":"play","index":0})
	var before := g.remaining(Sym.ATTACK)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == before + 2)
	g.abandon()
	g = fixture("she_hulk", 10)
	previous = HeroCard.from_dict(db.heroes["she_hulk"].deck[8], "she_hulk")
	g.storyline.append({"type":"hero","hero":g.active_hero(),"card":previous})
	g.perform({"kind":"play","index":0})
	before = g.remaining(Sym.ATTACK)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == before + 3)
	g.abandon()
	g = fixture("nova", 10)
	g.locations[1].tokens = [Sym.CIVILIAN,Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().location == 0 and g.locations[1].tokens.is_empty())
	g.abandon()


func test_last_three() -> void:
	for id in ["vision", "elektra", "yondu"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			assert(ActionArt.front(card) != null, card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("vision", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().invulnerable)
	g.abandon()
	g = fixture("vision", 11)
	g.locations[1].tokens = [Sym.THUG,Sym.THUG,Sym.CIVILIAN,Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().tokens[Sym.WILD] == 1)
	g.abandon()
	g = fixture("vision", 12)
	var previous := HeroCard.from_dict({"id":"prior_attack","symbols":["attack","attack"]}, "iron_man")
	g.storyline.append({"type":"hero","hero":g.heroes[1],"card":previous})
	g.villain.location = 0
	var health := g.villain.health
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.villain.health == health - 2)
	g.abandon()
	g = fixture("elektra", 10)
	g.perform({"kind":"play","index":0})
	var before := g.remaining(Sym.ATTACK)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == before + 2)
	g.abandon()
	g = fixture("elektra", 11)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.active_hero().invulnerable)
	g.abandon()
	g = fixture("elektra", 12)
	g.villain.location = 3
	g.locations[1].tokens = [Sym.THUG]
	g.locations[5].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[1].tokens.is_empty() and g.locations[5].tokens.is_empty())
	g.abandon()
	g = fixture("yondu", 9)
	g.locations[0].tokens = [Sym.THUG,Sym.CIVILIAN,Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.locations[0].tokens == [Sym.CIVILIAN,Sym.THUG,Sym.THUG])
	g.abandon()
	g = fixture("yondu", 11)
	g.villain.location = 3
	g.locations[0].tokens = [Sym.THUG,Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, {"location":1,"kind":"thug"})
	assert(g.locations[0].tokens.is_empty() and g.locations[1].tokens.is_empty())
	g.abandon()
	g = fixture("yondu", 12)
	g.locations[0].tokens = [Sym.THUG,Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[0].tokens.size() == 1 and g.locations[1].tokens.is_empty() and g.locations[3].tokens.size() == 1)
	g.abandon()


func test_batch_two_initial() -> void:
	for id in ["america_chavez","luke_cage","ghost_rider","war_machine","spider_woman","squirrel_girl","jessica_jones"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			assert(ActionArt.front(card) != null, card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("america_chavez", 10)
	g.perform({"kind":"play","index":0})
	var before := g.remaining(Sym.WILD)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.WILD) == before + 2)
	g.abandon()
	g = fixture("luke_cage", 10)
	g.perform({"kind":"play","index":0})
	before = g.remaining(Sym.ATTACK)
	g.perform({"kind":"special"})
	assert(g.remaining(Sym.ATTACK) == before + g.active_hero().hand.size())
	g.abandon()
	g = fixture("ghost_rider", 11)
	g.locations[0].tokens = [Sym.THUG,Sym.THUG,Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[0].tokens == [Sym.CIVILIAN])
	g.abandon()
	g = fixture("war_machine", 11)
	g.villain.location = 3
	g.locations[1].tokens = [Sym.THUG,Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[1].tokens.is_empty() and g.active_hero().location == 0)
	g.abandon()
	g = fixture("spider_woman", 11)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.villain_delay == 1)
	g.abandon()
	g = fixture("squirrel_girl", 11)
	var first := MasterPlanCard.from_dict({"id":"first","move":2})
	var second := MasterPlanCard.from_dict({"id":"second","move":1})
	g.villain.deck = Deck.new([first,second])
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, true)
	assert(g.villain.deck.cards == [second,first])
	g.abandon()
	g = fixture("jessica_jones", 10)
	g.villain.deck = Deck.new([first,second])
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().tokens[Sym.WILD] == 2 and g.villain.deck.cards[0] == first)
	g.abandon()


func test_batch_two_turn_effects() -> void:
	for id in ["quicksilver","daredevil","blade"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			assert(ActionArt.front(card) != null, card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("quicksilver", 10)
	g.locations[1].tokens = [Sym.CIVILIAN,Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	assert(g.turn.get("speed_rescue",false))
	assert(not g.move_targets().has(2))
	g.perform({"kind":"move","to":1})
	choose_value(g, true)
	assert(g.locations[1].tokens.size() == 1)
	g.perform({"kind":"move","to":0})
	assert(g.active_hero().location == 0)
	g.abandon()
	g = fixture("quicksilver", 11)
	g.locations[1].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"move","to":1})
	choose_value(g, true)
	assert(g.locations[1].tokens.is_empty())
	g.abandon()
	g = fixture("quicksilver", 12)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"move","to":1})
	choose_value(g, true)
	assert(g.heroes[1].location == 1)
	g.abandon()
	g = fixture("daredevil", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"move","to":1})
	choose_value(g, Sym.ATTACK)
	assert(g.active_hero().tokens[Sym.ATTACK] == 1)
	g.abandon()
	g = fixture("daredevil", 11)
	g.locations[0].tokens = [Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"rescue"})
	assert(g.active_hero().tokens[Sym.MOVE] == 1)
	g.abandon()
	g = fixture("daredevil", 12)
	g.locations[0].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"attack_thug"})
	assert(g.active_hero().tokens[Sym.MOVE] == 1)
	g.abandon()
	g = fixture("blade", 11)
	g.villain.location = 0
	var health := g.villain.health
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, {"kind":"villain"})
	g.perform({"kind":"attack_villain"})
	assert(g.villain.health == health - 2)
	g.abandon()

func test_plan_heroes() -> void:
	for id in ["black_cat", "adam_warlock"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("black_cat", 7)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, Sym.MOVE)
	choose_value(g, Sym.HEROIC)
	assert(g.active_hero().tokens[Sym.MOVE] == 1)
	assert(g.active_hero().tokens[Sym.HEROIC] == 1)
	g.abandon()
	g = fixture("black_cat", 9)
	g.perform({"kind":"play","index":0})
	assert(g.plan_luck_hero == g.active_hero())
	g.abandon()
	g = fixture("adam_warlock", 11)
	g.perform({"kind":"play","index":0})
	assert(g.protects_last_card(g.active_hero()))
	g.storyline.back()["facedown"] = true
	assert(not g.protects_last_card(g.active_hero()))
	g.abandon()
	g = fixture("adam_warlock", 12)
	g.perform({"kind":"play","index":0})
	var plan := MasterPlanCard.new()
	plan.name = "Verdeckt"
	g.villain.deck.cards = [plan]
	g._play_plan()
	assert(g.storyline.back().get("facedown", false))
	assert(not g.skip_next_plan)
	g.abandon()


func test_protection_heroes() -> void:
	for id in ["okoye", "mockingbird"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("okoye", 10)
	g.perform({"kind":"play","index":0})
	assert(g.active_hero().has_guard("dora_milaje"))
	var ally: HeroState = g.heroes[1]
	var before := g.active_hero().hand.size()
	var ally_before := ally.hand.size()
	g.damage_hero(ally, 1)
	g.process()
	choose_value(g, g.active_hero())
	if not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.active_hero().hand.size() == before - 1)
	assert(ally.hand.size() == ally_before)
	g.abandon()
	g = fixture("mockingbird", 10)
	g.perform({"kind":"play","index":0})
	assert(g.next_spawn_guard == g.active_hero())
	var plan := MasterPlanCard.new()
	g._resolve_revealed_plan(plan)
	assert(g.plan_spawn_guard == g.active_hero())
	g.place_token(0, Sym.THUG)
	g.place_token(0, Sym.CIVILIAN)
	assert(g.locations[0].tokens.is_empty())
	g.place_token(1, Sym.THUG)
	assert(g.locations[1].tokens.size() == 1)
	g._end_plan()
	assert(g.plan_spawn_guard == null)
	g.abandon()

func test_magic_heroes() -> void:
	for id in ["doctor_strange", "scarlet_witch"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("doctor_strange", 12)
	var plan := MasterPlanCard.new()
	g.villain.deck.cards = [plan]
	g.perform({"kind":"play","index":0})
	assert(g.revealed_top_plan() == plan)
	g.storyline.back()["facedown"] = true
	assert(g.revealed_top_plan() == null)
	g.abandon()
	g = fixture("doctor_strange", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 3)
	assert(g.active_hero().location == 3)
	g.abandon()
	g = fixture("scarlet_witch", 12)
	g.perform({"kind":"play","index":0})
	assert(g.next_psionic_field)
	g._resolve_revealed_plan(plan)
	assert(g.plan_psionic_field and not g.next_psionic_field)
	var hero := g.active_hero()
	var before := hero.hand.size()
	g.damage_hero(hero,1)
	assert(hero.hand.size() == before and hero in g.psionic_protected)
	g._end_plan()
	assert(not g.plan_psionic_field and g.psionic_protected.is_empty())
	g.abandon()

func test_nebula() -> void:
	var hero := HeroState.from_dict(db.heroes["nebula"], 0)
	assert(hero.deck.size() == 12)
	assert(TableStyle.portrait(hero.id) != null)
	for card in hero.deck.cards:
		assert(ResourceLoader.exists(card.art), card.id)
		for effect in card.special_effects:
			assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("nebula", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g, 1)
	assert(g.active_hero().hand.size() == 3)
	g.abandon()
	g = fixture("nebula", 11)
	g.locations[1].tokens = [Sym.THUG]
	g.locations[5].tokens = [Sym.THUG]
	g.villain.location = 3
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[1].tokens.is_empty() and g.locations[5].tokens.is_empty())
	g.abandon()
	g = fixture("nebula", 12)
	var plan := MasterPlanCard.new()
	var replacement := MasterPlanCard.new()
	g.villain.deck.cards = [plan,replacement]
	g.perform({"kind":"play","index":0})
	var original: HeroCard = g.turn.card
	var hand_card: HeroCard = g.active_hero().hand[0]
	g.perform({"kind":"special"})
	choose_value(g, 0)
	choose_value(g, 0)
	assert(g.active_hero().hand[0] == original)
	assert(g.storyline.back().card == hand_card)
	assert(g.turn.card == hand_card)
	assert(g.villain.deck.cards == [replacement])
	g.abandon()

func test_remote_heroes() -> void:
	for id in ["mantis", "ms_marvel"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("mantis", 10)
	g.locations[3].tokens = [Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"rescue","location":3})
	assert(g.locations[3].tokens.is_empty() and g.active_hero().location == 0)
	g.abandon()
	g = fixture("ms_marvel", 10)
	g.locations[1].tokens = [Sym.THUG]
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"attack_thug","location":3})
	assert(g.locations[3].tokens.size() == 1)
	g.perform({"kind":"attack_thug","location":1})
	assert(g.locations[1].tokens.is_empty() and g.active_hero().location == 0)
	g.abandon()

func test_marksman_heroes() -> void:
	for id in ["hawkeye", "punisher"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("hawkeye", 10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"marksman_convert","symbol":Sym.MOVE})
	assert(g.turn.pool[Sym.ATTACK] == 2 and g.turn.pool[Sym.MOVE] == 0)
	g.perform({"kind":"marksman_convert","symbol":Sym.ATTACK})
	assert(g.turn.pool[Sym.ATTACK] == 2)
	g.abandon()
	g = fixture("hawkeye", 11)
	g.locations[3].tokens = [Sym.THUG,Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[3].tokens.is_empty())
	g.abandon()
	g = fixture("hawkeye", 12)
	g.locations[0].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	var count := g.active_hero().hand.size()
	g.damage_hero(g.active_hero(), 1)
	g.process()
	choose_value(g,"thug")
	assert(g.locations[0].tokens.is_empty() and g.active_hero().hand.size() == count)
	g.abandon()
	g = fixture("punisher", 11)
	g.locations[2].tokens = [Sym.THUG,Sym.THUG]
	g.locations[1].tokens = [Sym.THUG]
	g.locations[3].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g,2)
	assert(g.locations[1].tokens.is_empty() and g.locations[2].tokens.is_empty() and g.locations[3].tokens.is_empty())
	g.abandon()

func test_director_duck() -> void:
	for id in ["nick_fury", "howard_the_duck"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("nick_fury",12)
	var ally: HeroState = g.heroes[1]
	ally.location = 2
	g.locations[2].tokens = [Sym.THUG,Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	choose_value(g,ally)
	assert(g.locations[2].tokens.is_empty())
	g.abandon()
	g = fixture("howard_the_duck",11)
	g.villain.location = 0
	g.villain.health = 5
	g.locations[0].tokens = [Sym.THUG]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.villain.health == 1 and g.turn.no_attack_actions)
	g.active_hero().tokens[Sym.WILD] = 2
	assert(not g._pool_has(Sym.ATTACK))
	assert(not g.get_actions().any(func(a): return a.kind == "attack_thug" or a.kind == "attack_villain"))
	g.abandon()

func test_moon_spider() -> void:
	for id in ["moon_knight", "spider_man_2099"]:
		var hero := HeroState.from_dict(db.heroes[id], 0)
		assert(hero.deck.size() == 12, id)
		assert(TableStyle.portrait(id) != null, id)
		for card in hero.deck.cards:
			assert(ResourceLoader.exists(card.art), card.id)
			for effect in card.special_effects:
				assert(EffectLibrary.new().has_op(effect.op), card.id)
	var g := fixture("moon_knight",10)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.turn.pool[Sym.WILD] == 1)
	g.abandon()
	g = fixture("moon_knight",11)
	g.perform({"kind":"play","index":0})
	var count := g.active_hero().hand.size()
	g.damage_hero(g.active_hero(),2)
	g.process()
	choose_value(g,3)
	assert(g.active_hero().location == 3 and g.active_hero().hand.size() == count)
	g.abandon()
	g = fixture("moon_knight",12)
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.active_hero().hand.size() == 3)
	g.abandon()
	g = fixture("spider_man_2099",10)
	g.locations[3].tokens = [Sym.CIVILIAN]
	g.perform({"kind":"play","index":0})
	g.perform({"kind":"special"})
	assert(g.locations[3].tokens.is_empty() and g.active_hero().location == 0)
	g.abandon()
	g = fixture("spider_man_2099",11)
	g.perform({"kind":"play","index":0})
	count = g.active_hero().hand.size()
	g.damage_hero(g.active_hero(),2)
	g.process()
	assert(g.active_hero().hand.size() == count)
	g.abandon()
