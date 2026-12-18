extends SceneTree
## Special cards of the second hero batch and later heroes (plans, protection, magic,
## Nebula, remote actions, Master Marksman, Nick Fury and Howard, Moon Knight and the
## spiders). Split from new_heroes_test.gd; tables from hero_fixture.gd.
const Fixture := preload("res://tests/hero_fixture.gd")
var db := ContentDB.new()

func _initialize() -> void:
	run.call_deferred()

func fixture(id: String, number: int) -> GameController:
	return Fixture.fixture(db, id, number)

func choose_value(g: GameController, value: Variant) -> void:
	Fixture.choose_value(g, value)

func run() -> void:
	db.load_all()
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
	print("HERO_BATCH_TWO_OK")
	quit()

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
