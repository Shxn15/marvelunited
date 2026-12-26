extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var db := ContentDB.new()
	db.load_all()
	for i in 300:
		var id := "synthetic_%03d" % i
		db.heroes[id] = {"id":id,"name":"Testheld %d" % i}
	for i in 100:
		var id := "synthetic_villain_%03d" % i
		var actor: Dictionary = db.villains["ultron"].duplicate(true)
		actor.id = id
		actor.name = "Testschurke %d" % i
		db.villains[id] = actor
	for i in 150:
		var id := "synthetic_location_%03d" % i
		db.locations[id] = {"id": id, "name": id}
	var selection := preload("res://scripts/view/hero_selection.gd").new()
	root.add_child(selection)
	selection._catalog.settings_path = "user://roster_test_favorites.cfg"
	selection.hero_visibility_path = "user://roster_test_visibility.cfg"
	if FileAccess.file_exists(selection.hero_visibility_path):
		DirAccess.remove_absolute(selection.hero_visibility_path)
	if FileAccess.file_exists("user://roster_test_last.cfg"):
		DirAccess.remove_absolute("user://roster_test_last.cfg")
	if FileAccess.file_exists(selection._catalog.settings_path):
		DirAccess.remove_absolute(selection._catalog.settings_path)
	selection.setup(db, func(_ids): pass)
	selection.set_process(false)
	await process_frame
	await process_frame
	# Whoever was played in other tests would come first in the band.
	selection._played.clear()
	selection.enter_mode("play")
	selection.get_node("MainMenu").hide()
	await process_frame
	var screen: SelectionScreen = selection.screen
	var heroes: Array = selection.list_of("hero")
	assert(heroes.size() >= 300 and selection.list_of("villain").size() >= 100 and screen.band.ids == heroes)
	# However many there are, only those in sight are drawn.
	assert(screen.band._window().size() <= 13)
	screen.open_board(SelectionScreen.Board.ACTORS)
	var grid := screen.actors.grid
	assert(grid.ids.size() == heroes.size() and grid._last_first() > 0 and grid._window().size() < heroes.size())
	assert(grid.rect_of(grid._window().back()).size.x > 40.0)
	screen.close_board()
	# Another hero for the place whose turn it is, never the same one twice.
	selection._show_foe_page()
	assert(not selection._choosing_foe, "nobody to play with yet")
	selection._choose_random()
	selection._choose_random()
	assert(selection._selected.size() == 2 and selection._selected[0] != selection._selected[1])
	selection._selected.assign([heroes[0], heroes.back()])
	selection._refresh()
	selection._toggle(heroes[0])
	assert(selection._selected == [heroes.back()] and selection.turn() == 1)
	selection._toggle(heroes[0])
	selection._toggle(heroes[1])
	assert(selection._selected == [heroes.back(), heroes[0]], "the phone never replaces somebody")
	selection._show_foe_page()
	assert(selection._choosing_foe and screen.band.ids == selection.band_of("villain") and screen.band._window().size() <= 13)
	selection._show_hero_page()
	# Search names, favourites, sets.
	var filter: RosterFilter = selection.filters.hero
	filter.query = "tony stark"
	assert(selection.list_of("hero") == ["iron_man"])
	selection._favorite("hero", "iron_man")
	filter.query = ""
	assert(selection.band_of("hero")[0] == "iron_man" and selection.list_of("hero")[0] != "iron_man")
	filter.favorites = true
	assert(selection.list_of("hero") == ["iron_man"])
	filter.clear()
	assert(filter.open())
	var persisted := RosterCatalog.new()
	persisted.settings_path = selection._catalog.settings_path
	persisted.load_favorites()
	assert(persisted.is_favorite("hero","iron_man"))
	assert(persisted.sorted_ids(db.heroes,"hero","","Wakanda","",false,0) == ["black_panther","okoye","shuri"])
	assert(persisted.sorted_ids(db.heroes,"hero","","","Grundspiel",false,0).size() == 7)
	selection._set_hero_visible(false,"iron_man")
	assert(not selection.list_of("hero").has("iron_man") and selection.everybody().has("iron_man"))
	var visibility := ConfigFile.new()
	assert(visibility.load(selection.hero_visibility_path) == OK)
	assert(visibility.get_value("heroes","hidden",[]).has("iron_man"))
	selection._show_all_heroes()
	assert(selection.list_of("hero").has("iron_man"))
	DirAccess.remove_absolute(selection.hero_visibility_path)
	selection.filters.villain.query = "taskmaster"
	assert(selection.list_of("villain") == ["taskmaster"])
	selection._choose_random_foe()
	assert(selection._villain == "taskmaster")
	selection.filters.villain.query = ""
	selection.filters.villain.pack = "Return of the Sinister Six"
	assert(selection.list_of("villain").size() == 7 and selection.list_of("villain").has("sinister_six"), "the six and all of them together")
	selection.filters.villain.clear()
	DirAccess.remove_absolute(selection._catalog.settings_path)
	_check_symbols(db)
	selection._open_gallery("ant_man")
	assert(selection._wiki_profiles.has("iron_man"))
	assert(not selection._wiki_profiles.has("ant_man"))
	selection._show_page(db.heroes["ant_man"],1,true)
	assert(selection._gallery_pending.size() == 12)
	selection._show_page(db.heroes["ant_man"],2,true)
	assert(selection._gallery_pending.is_empty() and selection._page.get_child_count() == 0)
	selection._show_page(db.heroes["ant_man"],1,true)
	assert(selection._gallery_pending.size() == 12)
	selection._pump_gallery()
	assert(selection._gallery_pending.size() == 11)
	assert(selection._page.get_child(0).texture != null)
	selection._close_gallery()
	assert(selection._gallery_pending.is_empty())
	assert(not selection._portraits_reported)
	assert(not selection._previews.group_ready("actor"))
	assert(not selection._previews.group_ready("location"))
	assert(selection._previews.cached_count() == 0)
	selection._open_location_pool()
	assert((selection._location_dialog.get_theme_stylebox("panel") as StyleBoxTexture).texture == HudSkin.art("panel_dark"))
	var regular := preload("res://scripts/core/location_pool.gd").enabled_ids(db, [])
	assert(not selection._location_checks.has("sanctuary_thanos"))
	assert(selection._location_checks.size() == regular.size())
	assert(selection._location_images.size() == regular.size())
	assert(selection._location_statuses.size() == regular.size())
	assert(selection._location_checks["central_park"].toggle_mode)
	selection._location_search.text = "Central Park"
	selection._filter_locations()
	assert(selection._location_checks["central_park"].visible)
	assert(not selection._location_checks["shield_hq"].visible)
	selection._location_checks["central_park"].mouse_entered.emit()
	assert(selection._location_preview_title.text == db.locations["central_park"].name)
	assert(selection._location_preview.texture == null)
	assert(selection._hover_id == "central_park")
	selection._location_checks["central_park"].mouse_exited.emit()
	assert(selection._hover_id.is_empty())
	selection._close_location_pool()
	assert(selection._location_checks.is_empty())
	selection.free()
	_check_last_team(db)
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
	_check_storyline(hero)
	print("SELECTION_SCALING_OK")
	quit()


func _check_storyline(hero: HeroState) -> void:
	var game := GameController.new()
	game.villain = VillainState.new()
	game.villain.id = "ultron"
	game.villain.name = "Ultron"
	var host := Control.new()
	host.size = Vector2(1920,1080)
	root.add_child(host)
	var bar := StorylineBar.new()
	host.add_child(bar)
	bar.build(game)
	var summary := {"overview":"Test","plot":"","life":"4/4","master_count":"10/12"}
	bar.refresh(summary)
	assert(bar.cards.get_child_count() == 0 and bar._prev.disabled and bar._next.disabled)
	# A missing card front must never prevent symbols or a portrait appearing.
	for i in 300:
		var paper := HeroCard.new()
		paper.symbols = [Sym.MOVE,Sym.ATTACK]
		game.storyline.append({"type":"hero","card":paper,"hero":hero})
	bar.refresh(summary)
	assert(bar.cards.get_child_count() == 6)
	var last: StoryStrip = bar.cards.get_child(-1)
	assert(last.number == 300 and last._latest and last._face != null)
	assert(last.card.symbols == [Sym.MOVE,Sym.ATTACK] and last.actor_id == hero.id)
	assert(last._tint == hero.color and last._frame == HudSkin.art("skin_hero"))
	var preview := "res://assets/previews/%s.webp" % hero.id
	if ResourceLoader.exists(preview):
		assert(last._face.resource_path == preview and last._face.get_width() <= 256)
	bar._prev.pressed.emit()
	assert(bar.cards.get_child(0).number == 294 and not bar.cards.get_child(-1)._latest)
	var old := bar.cards.get_child(0)
	bar.refresh(summary)
	assert(bar.cards.get_child(0) == old)
	bar.page(-500)
	assert(bar.cards.get_child(0).number == 1 and bar._prev.disabled)
	bar._next.pressed.emit()
	assert(bar.cards.get_child(0).number == 2)
	host.size.x = 1600
	assert(bar.cards.get_child_count() == 4)
	for card in bar.cards.get_children():
		assert(card.position.x >= 0 and card.position.x + card.size.x <= bar.cards.size.x)
	game.storyline.append({"type":"villain","card":MasterPlanCard.new()})
	bar.refresh(summary)
	assert(bar.cards.get_child(-1).number == 301 and bar._deck.text == "10/12")
	bar.set_revealing(true)
	host.size.x = 1920
	bar.page(-1)
	assert(bar.cards.get_child(-1).number == 301 and not bar.cards.get_child(-1).visible)
	bar.set_revealing(false)
	assert(bar.cards.get_child(-1).visible and bar._next.disabled)
	game.storyline.resize(2)
	bar.refresh(summary)
	assert(bar.cards.get_child_count() == 2 and bar.cards.get_child(0).number == 1)
	host.free()


## The team and the opponent of the last match stand there the next time.
func _check_last_team(db: ContentDB) -> void:
	WipSettings.persist = true
	var path := "user://roster_test_last.cfg"
	var first := _with_last_team(db, path)
	assert(first._selected.is_empty() and first._count == 2, "nobody has played here yet")
	first._set_count(3)
	for id: String in ["thor", "hulk", "wasp"]:
		first.pick(id)
	first._choose_villain("red_skull")
	first._keep_team()
	first.free()
	var second := _with_last_team(db, path)
	assert(second._selected == ["thor", "hulk", "wasp"] and second._count == 3 and second._villain == "red_skull" and second.turn() == 0)
	second._db.heroes.erase("hulk")
	second.free()
	var third := _with_last_team(db, path)
	assert(third._selected == ["thor", "wasp"] and third._count == 3 and third.turn() == 2 and not third.can_launch())
	third.free()
	DirAccess.remove_absolute(path)
	WipSettings.persist = false


func _with_last_team(db: ContentDB, path: String) -> HeroRoster:
	var selection: HeroRoster = preload("res://scripts/view/hero_selection.gd").new()
	root.add_child(selection)
	selection.last_path = path
	selection.hero_visibility_path = "user://roster_test_visibility.cfg"
	selection.setup(db, func(_ids: Array) -> void: pass)
	selection.set_process(false)
	return selection


## User-supplied reference decks, including a card printed three times.
func _check_symbols(db: ContentDB) -> void:
	for known: Array in [["captain_america", [5, 4, 7, 3]], ["beta_ray_bill", [6, 6, 4, 3]], ["iron_man", [6, 4, 5, 3]]]:
		assert(SymbolRows.of_hero(db.heroes[known[0]]) == known[1], known[0])
	assert(SymbolRows.of_foe(db.villains.ultron, 2) == [5, 7, 3, 4])
	assert(SymbolRows.of_foe(db.villains.sinister_six, 2)[0] == 16)
	assert(RosterCatalog.health_text(db.villains.dormammu, 2) == "10 MASTERPLÄNE")
	# However many symbols there are, the cells stay in their room.
	var rows := SymbolRows.rows(64.0, 306.0)
	root.add_child(rows)
	for counts: Array in [[1, 0, 2, 3], [16, 11, 0, 9]]:
		rows.show_values(counts, false, true)
		for bar in rows._bars:
			assert(bar.position.x + bar.size.x - SymbolRows.PAD <= rows.size.x + 0.5)
	rows.free()
