extends SceneTree
## Decks, Kartenstreifen und die vier verschiedenen Sonderfähigkeiten.

var db := ContentDB.new()
var g: GameController


func _new_card(hero_index: int, id: String) -> void:
	g = GameController.new()
	g.setup(db,16)  # Kein Virus am Startort, keine offene Schurkenentscheidung.
	g.current_hero = hero_index
	var h := g.active_hero()
	h.draw_cards(12)
	var picked: HeroCard = h.hand.filter(func(c): return c.id == id).front()
	h.hand.erase(picked)
	h.deck.cards = h.hand
	h.hand = [picked]
	h.draw_cards(1)
	g.perform({"kind":"play","index":0})
	assert(g.turn.card == picked)
	g.perform({"kind":"special"})


func _init() -> void:
	db.load_all()
	db.scenario["location_pool"] = preload("res://tests/base_match.gd").LOCATIONS.duplicate()
	var decks := {
		"iron_man":["M","M","MH","MA","H","H","HH","A","AA","AA","J","JJ"],
		"black_widow":["M","MH","MH","MA","HH","A","AA","J","JJ","A","A","A"]
	}
	var letters := {Sym.MOVE:"M",Sym.HEROIC:"H",Sym.ATTACK:"A",Sym.WILD:"J"}
	for id in decks:
		var h := HeroState.from_dict(db.heroes[id],0)
		var total := 0
		assert(h.deck.size()==12)
		for i in 12:
			var c: HeroCard = h.deck.cards[i]
			var key := ""
			for sym in c.symbols:
				key += letters[sym]
				assert(ActionArt.ICONS[sym] is Texture2D)
			assert(key == decks[id][i])
			var strip := ActionArt.strip(c) as AtlasTexture
			assert(strip and strip.region.size.y > 200 and strip.region.end.y == strip.atlas.get_height())
			if c.has_special():
				total += 1
		assert(total == 3)
	var captain := HeroState.from_dict(db.heroes["captain_america"], 0)
	assert(TableStyle.portrait("captain_america") != null)
	assert(captain.deck.size() == 12)
	for c in captain.deck.cards:
		assert(ActionArt.front(c) != null)
	_new_card(0,"iron_man_02")
	assert(g.pending.kind == "hero")
	g.resolve_choice(0)
	assert(g.pending.kind == "hero")
	g.resolve_choice(1)
	assert(g.heroes[0].tokens.attack == 1 and g.heroes[1].tokens.attack == 1)
	assert(g.remaining(Sym.MOVE) == 1 and g.remaining(Sym.ATTACK) == 1)
	assert(not g.get_actions().any(func(a): return a.kind == "special"))
	_new_card(0,"iron_man_08")
	g.resolve_choice(0)
	g.resolve_choice(0)
	assert(g.remaining(Sym.MOVE) == 2 and g.move_targets().size() == 4)
	for n in 3:
		_new_card(0,"iron_man_06")
		assert(g.pending.options.size() == 3)
		g.resolve_choice(n)
		assert(g.active_hero().hand.size() == 1 + n)
	for option in 2:
		_new_card(1,"black_widow_10")
		assert(g.pending.kind == "masterplan")
		var deck := g.villain.deck
		var first: MasterPlanCard = deck.cards.front()
		assert(first.name in g.pending.prompt)
		g.resolve_choice(option)
		assert(deck.size() == 11)
		assert(first == (deck.cards.front() if option == 0 else deck.cards.back()))
		assert(g.remaining(Sym.ATTACK) == 1)
	print("CARDS_TEST_OK")
	quit()
