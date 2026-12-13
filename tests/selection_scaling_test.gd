extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var db := ContentDB.new()
	db.load_all()
	for i in 200:
		var id := "synthetic_%03d" % i
		db.heroes[id] = {"id":id,"name":"Testheld %d" % i}
	var selection := preload("res://scripts/view/hero_selection.gd").new()
	root.add_child(selection)
	selection.setup(db, func(_ids): pass)
	selection.set_process(false)
	await process_frame
	await process_frame
	assert(selection._hero_ids.size() >= 207)
	assert(selection._tiles.size() <= 30)
	var first: String = selection._hero_ids[0]
	selection._toggle(first)
	assert(selection._tiles[first].chosen)
	selection._hero_scroll.scroll_horizontal = int(selection._hero_scroll.get_h_scroll_bar().max_value)
	await process_frame
	selection._refresh_visible_heroes()
	var last: String = selection._hero_ids.back()
	assert(selection._tiles.has(last))
	assert(not selection._tiles.has(first))
	assert(selection._tiles.size() <= 30)
	selection._toggle(last)
	assert(selection._selected == [first,last])
	selection._hero_scroll.scroll_horizontal = 0
	await process_frame
	selection._refresh_visible_heroes()
	assert(selection._tiles[first].chosen)
	assert(selection._tiles[first].order == 1)
	selection._choose_random()
	assert(selection._selected.size() == 2 and selection._selected[0] != selection._selected[1])
	var chosen: Array = selection._selected.duplicate()
	selection._choose_random()
	assert(selection._selected == chosen)
	assert(selection._tiles.size() <= 30)
	selection.free()
	# Repeated HUD refreshes must not rebuild unchanged cards or leave stale callbacks.
	var hand := HandView.new()
	root.add_child(hand)
	var hero := HeroState.from_dict(db.heroes["ant_man"], 0)
	var cards := [hero.deck.cards[0], hero.deck.cards[1]]
	var calls: Array = []
	hand.show_hand(cards, Color.WHITE, "Test", func(i): calls.append(i))
	var first_card: CardView = hand._cards[0]
	hand.show_hand(cards, Color.WHITE, "Test", func(i): calls.append(i + 10))
	assert(hand._cards[0] == first_card)
	hand._on_card_pressed(first_card)
	assert(calls == [10])
	hand.show_hand([cards[1]], Color.WHITE, "Test", Callable())
	assert(hand._cards.size() == 1 and hand._cards[0] != first_card)
	assert(not hand._cards[0].interactive)
	hand.free()
	# In CI the generated strip must be small; editor fallback remains valid.
	var strip_path := "res://assets/previews/strips/ant_man/cards/01.webp"
	var strip := ActionArt.story_strip(cards[0])
	assert(strip != null)
	if ResourceLoader.exists(strip_path):
		assert(strip.get_width() <= 384)
		assert(not strip is AtlasTexture)
	else:
		assert(strip is AtlasTexture)
	print("SELECTION_SCALING_OK")
	quit()
