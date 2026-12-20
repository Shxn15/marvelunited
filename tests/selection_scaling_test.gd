extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var layout := preload("res://scripts/view/selection_layout.gd")
	assert(layout.hero_window(0.0, 1257.0, 300, 10.0, 111.0, 2, 1) == Vector2i(0, 27))
	assert(layout.hero_window(20000.0, 1257.0, 300, 10.0, 111.0, 2, 1) == Vector2i(299, 299))
	assert(layout.hero_window(0.0, 1257.0, 0, 10.0, 111.0, 2, 1) == Vector2i(-1, -1))
	assert(layout.foe_window(0.0, 800.0, 100, 184.0) == Vector2i(0, 5))
	assert(layout.foe_window(20000.0, 800.0, 100, 184.0) == Vector2i(99, 99))
	assert(layout.foe_window(0.0, 800.0, 0, 184.0) == Vector2i(-1, -1))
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
	if FileAccess.file_exists(selection._catalog.settings_path):
		DirAccess.remove_absolute(selection._catalog.settings_path)
	selection.setup(db, func(_ids): pass)
	selection.set_process(false)
	await process_frame
	await process_frame
	assert(selection._hero_ids.size() >= 300)
	assert(selection._foe_ids.size() >= 100)
	assert(selection._skylines.size() == 2 and root.size_changed.is_connected(selection._fit_sky))
	for sky in selection._skylines:
		assert(sky.size == root.get_visible_rect().size)
	assert(selection._skylines[0].material == null and selection._skylines[1].material is ShaderMaterial)
	assert(selection._hero_page.visible and not selection._foe_page.visible)
	assert(selection._next.disabled)
	await _check_draft(selection)
	for scroll in [selection._hero_scroll, selection._foe_scroll]:
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		assert(bar.custom_minimum_size.x == 14)
		assert((bar.get_theme_stylebox("scroll") as StyleBoxTexture).texture == HudSkin.art("scroll_track_v"))
		assert((bar.get_theme_stylebox("grabber") as StyleBoxTexture).texture == HudSkin.art("scroll_thumb_v_normal"))
		assert((bar.get_theme_stylebox("grabber_highlight") as StyleBoxTexture).texture == HudSkin.art("scroll_thumb_v_hover"))
		assert((bar.get_theme_stylebox("grabber_pressed") as StyleBoxTexture).texture == HudSkin.art("scroll_thumb_v_pressed"))
	assert((selection._next.get_theme_stylebox("normal") as StyleBoxTexture).texture == HudSkin.art("btn_primary_normal"))
	assert((selection._next.get_theme_stylebox("disabled") as StyleBoxTexture).texture == HudSkin.art("btn_primary_disabled"))
	assert((selection._back.get_theme_stylebox("normal") as StyleBoxTexture).texture == HudSkin.art("btn_paper_normal"))
	assert((selection._team_filter.get_popup().get_theme_stylebox("panel") as StyleBoxTexture).texture == HudSkin.art("panel_dark"))
	selection._show_foe_page()
	assert(not selection._choosing_foe)
	var initial_team: Array = selection._hero_ids.slice(0, 2)
	for id in initial_team:
		selection._toggle(id)
	assert(not selection._next.disabled)
	selection._next.pressed.emit()
	await process_frame
	assert(selection._choosing_foe and selection._foe_page.visible and not selection._hero_page.visible)
	assert(selection._selected == initial_team)
	assert(selection._foes.size() <= 84)
	var first_foe: String = selection._foe_ids[0]
	selection._choose_villain(first_foe)
	_check_foe_draft(selection)
	selection._foe_scroll.scroll_vertical = int(selection._foe_scroll.get_v_scroll_bar().max_value)
	await process_frame
	selection._refresh_visible_foes()
	var last_foe: String = selection._foe_ids.back()
	assert(selection._foes.has(last_foe))
	assert(not selection._foes.has(first_foe))
	assert(selection._foes.size() <= 84 and selection._villain == first_foe)
	selection._choose_villain(last_foe)
	selection._foe_scroll.scroll_vertical = 0
	await process_frame
	selection._refresh_visible_foes()
	assert(selection._villain == last_foe and selection._foes.has(first_foe))
	selection._choose_villain(first_foe)
	selection._back.pressed.emit()
	await process_frame
	assert(selection._hero_page.visible and not selection._foe_page.visible)
	assert(selection._selected == initial_team and selection._villain == first_foe)
	for id in initial_team:
		selection._toggle(id)
	assert(selection._next.disabled)
	assert(selection._tiles.size() <= 96)
	var first: String = selection._hero_ids[0]
	selection._toggle(first)
	assert(selection._tiles[first].chosen)
	selection._hero_scroll.scroll_vertical = int(selection._hero_scroll.get_v_scroll_bar().max_value)
	await process_frame
	selection._refresh_visible_heroes()
	var last: String = selection._hero_ids.back()
	assert(selection._tiles.has(last))
	assert(not selection._tiles.has(first))
	assert(selection._tiles.size() <= 96)
	selection._toggle(last)
	assert(selection._selected == [first,last])
	selection._hero_scroll.scroll_vertical = 0
	await process_frame
	selection._refresh_visible_heroes()
	assert(selection._tiles[first].chosen)
	assert(selection._tiles[first].order == 1)
	assert(selection._grid_position(12).y > selection._grid_position(0).y)
	assert(selection._grid_position(11).x > selection._grid_position(0).x)
	selection._choose_random()
	assert(selection._selected.size() == 2 and selection._selected[0] != selection._selected[1])
	var chosen: Array = selection._selected.duplicate()
	selection._choose_random()
	assert(selection._selected == chosen)
	assert(selection._tiles.size() <= 96)
	selection._hero_search.text = "tony stark"
	selection._apply_hero_filters()
	assert(selection._hero_ids == ["iron_man"])
	assert(selection._selected == chosen)
	var star: Button = selection._tiles["iron_man"]._favorite_button
	assert(star.text == "☆")
	selection._favorite("hero","iron_man")
	assert(star.text == "★" and star.get_theme_color("font_color") == TableStyle.GOLD)
	selection._refresh()
	assert(star.text == "★")
	selection._hero_search.text = ""
	selection._hero_favorites.set_pressed_no_signal(true)
	selection._apply_hero_filters()
	assert(selection._hero_ids == ["iron_man"])
	var persisted := RosterCatalog.new()
	persisted.settings_path = selection._catalog.settings_path
	persisted.load_favorites()
	assert(persisted.is_favorite("hero","iron_man"))
	assert(persisted.sorted_ids(db.heroes,"hero","","Wakanda","",false,0) == ["black_panther","okoye","shuri"])
	assert(persisted.sorted_ids(db.heroes,"hero","","","Grundspiel",false,0).size() == 7)
	selection._hero_search.text = "no matching hero"
	selection._apply_hero_filters()
	assert(selection._tiles.is_empty() and selection._hero_empty.visible)
	selection._reset_hero_filters()
	assert(selection._hero_ids.size() >= 300 and selection._tiles.size() <= 96)
	selection._set_hero_visible(false,"iron_man")
	assert(not selection._hero_ids.has("iron_man"))
	var visibility := ConfigFile.new()
	assert(visibility.load(selection.hero_visibility_path) == OK)
	assert(visibility.get_value("heroes","hidden",[]).has("iron_man"))
	selection._reset_hero_filters()
	assert(not selection._hero_ids.has("iron_man"))
	selection._set_hero_visible(true,"iron_man")
	assert(selection._hero_ids.has("iron_man"))
	DirAccess.remove_absolute(selection.hero_visibility_path)
	selection._foe_search.text = "taskmaster"
	selection._apply_foe_filters()
	assert(selection._foe_ids == ["taskmaster"] and selection._villain == first_foe)
	selection._favorite("villain","taskmaster")
	selection._foe_search.text = ""
	selection._foe_favorites.set_pressed_no_signal(true)
	selection._apply_foe_filters()
	assert(selection._foe_ids == ["taskmaster"])
	DirAccess.remove_absolute(selection._catalog.settings_path)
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


func _check_foe_draft(s: HeroRoster) -> void:
	var profile := s._foe_profile
	var team := s._selected.duplicate()
	assert(s._hero_scroll.size == s._foe_scroll.size)
	assert(s._foe_content.custom_minimum_size.x <= s._foe_scroll.size.x - 14)
	assert(s._foes.size() <= 40 and profile.position == s._profile.position)
	assert(s._review_slots[0].hero == s._slots[0].hero and not s._review_slots[0]._remove.visible)
	assert(s._review_slots[2].locked and s._review_slots[3].locked)
	assert(s._foes[s._foe_ids[5]].position.y > s._foes[s._foe_ids[4]].position.y)
	assert(s._foes.ultron.chosen and profile.actor_id == "ultron")
	assert(profile.counts == [5,7,3,4])
	assert(profile._specials[0]._effect.text == s._db.villains.ultron.bam.text)
	var confirmed := s._foe_health.text
	s._foes.dormammu.mouse_entered.emit()
	s._foes.dormammu.mouse_exited.emit()
	assert(profile.actor_id == "dormammu" and s._villain == "ultron")
	assert(s._foe_health.text == confirmed and profile._role.text == "UNVERWUNDBAR")
	profile.action.pressed.emit()
	assert(s._villain == "dormammu" and s._foe_health.text == "10 MASTERPLÄNE")
	s._foes.ultron.focus_entered.emit()
	assert(profile.actor_id == "ultron" and s._villain == "dormammu")
	s._foe_search.text = "nichts gefunden"
	s._apply_foe_filters()
	assert(s._foe_random.disabled and s._foe_empty.visible and s._villain == "dormammu")
	s._reset_foe_filters()
	var chip: Button = s._foe_chips["Return of the Sinister Six"]
	chip.button_pressed = true
	chip.pressed.emit()
	assert(s._foe_ids.size() == 6 and not s._foe_ids.has("sinister_six"))
	s._foe_random.pressed.emit()
	assert(s._villain in s._foe_ids and s._villain == profile.actor_id)
	s._reset_foe_filters()
	s._six.pressed.emit()
	assert(s._villain == "sinister_six" and s._six.button_pressed and not profile.favorite.visible)
	assert(profile._rows[0]._segments == 16 and profile.counts[0] == 16)
	profile.cards.pressed.emit()
	assert(s._page.get_child_count() == 16)
	for card in s._page.get_children():
		assert(card.position.x+card.size.x <= s._page.size.x and card.position.y+card.size.y <= s._page.size.y)
	s._show_page(s._db.villains.sinister_six,1,false)
	assert(s._page.get_child_count() == 6)
	s._close_gallery()
	# Exercise the real font and word wrap across all supplied villain texts.
	# Count the lines without the visible limit so clipping cannot hide overflow.
	for actor: Dictionary in s._db.villains.values():
		if str(actor.id).begins_with("synthetic_") or (actor.get("campaign_only",false) and not actor.has("members")):
			continue
		s._preview_villain(str(actor.id))
		_check_lines(profile._description, str(actor.name))
		for panel in profile._specials:
			_check_lines(panel._effect, str(actor.name) + " " + panel._name.text)
		assert(profile._specials[2].get_rect().end.x == profile.size.x)
	s._choose_villain("ultron")
	assert(not s._six.button_pressed and s._selected == team and profile.actor_id == s._villain)


func _check_lines(label: Label, caption: String) -> void:
	var limit := label.max_lines_visible
	label.max_lines_visible = -1
	var lines := label.get_line_count()
	label.max_lines_visible = limit
	if lines > limit:
		push_error("%s needs %d lines, only %d fit" % [caption,lines,limit])


func _check_draft(s: HeroRoster) -> void:
	# User-supplied reference decks, including a card printed three times.
	assert(s._grid_position(4).y == s._grid_position(0).y)
	assert(s._grid_position(5).x == s._grid_position(0).x)
	assert(s._grid_position(5).y > s._grid_position(0).y)
	assert(s._grid_size(300).x <= s._hero_scroll.size.x - 14)
	assert(s._selected.is_empty() and s._slots.size() == 4)
	assert(s._slots[0].ghost and s._slots[2].locked)
	s._tiles.captain_america.mouse_entered.emit()
	var profile := s._profile
	var cap := profile.current
	assert(cap.hero_id == "captain_america" and s._slots[0].hero == cap)
	assert(cap.counts == [5,4,7,3] and cap.total() == 19)
	assert([cap.grade(0), cap.grade(1), cap.grade(2), cap.grade(3)] == ["B","C","S","C"])
	assert(cap.cards == 12 and cap.special_count == 3 and cap.specials.size() == 1)
	assert(cap.specials[0].copies == 3 and s._selected.is_empty())
	s._tiles.captain_america.mouse_exited.emit()
	assert(profile.current == cap) # Profile controls stay reachable.
	s._tiles.beta_ray_bill.focus_entered.emit()
	var bill := profile.current
	assert(bill.counts == [6,6,4,3] and bill.exclusive and bill.origin.contains("ASGARD"))
	assert([bill.grade(0), bill.grade(1), bill.grade(2), bill.grade(3)] == ["B","B","B","C"])
	assert(s._summary("iron_man").counts == [6,4,5,3]) # JSON count field
	assert(s._summary("doctor_strange").specials.size() == 5)
	s._set_count(3)
	assert(s._sizes[3].button_pressed and not s._sizes[2].button_pressed)
	s._slots[0].pressed.emit()
	assert(s._selected == ["beta_ray_bill"] and not s._slots[0].ghost)
	var first_pulse: Tween = s._slots[0]._pulse
	assert(first_pulse and first_pulse.is_valid() and not s._slots[1]._pulse)
	s._preview_hero("captain_america")
	profile.action.pressed.emit()
	assert(s._selected == ["beta_ray_bill","captain_america"])
	assert(s._slots[0]._pulse == first_pulse and s._slots[1]._pulse.is_valid())
	s._toggle("black_widow")
	assert(not s._next.disabled and s._random.disabled and s._slots[3].locked)
	s._preview_hero("iron_man")
	assert(profile.action.disabled and not s._slots[3].ghost)
	s._toggle("iron_man")
	assert(s._selected.size() == 3)
	# Reassign all three occupied seats while the bursts are still active.
	for slot in s._slots.slice(0,3):
		slot._animate(0.10)
		assert(slot.scale != Vector2.ONE)
	s._slots[0]._remove.pressed.emit()
	assert(s._selected == ["captain_america","black_widow"] and s._tiles.black_widow.order == 2)
	assert(s._slots[0].hero == cap and s._slots[2].ghost and s._next.disabled)
	# In 4.3 a killed tween can stay valid until the tree removes it.
	# Check the actual seat state immediately and after the next tween tick.
	for slot in s._slots.slice(0,3):
		assert(slot._pulse == null and slot._impact == 1.0 and slot.scale == Vector2.ONE)
	await process_frame
	await process_frame
	for slot in s._slots.slice(0,3):
		assert(slot._impact == 1.0 and slot.scale == Vector2.ONE)
	s._set_count(2)
	assert(s._slots[2].locked and not s._slots[2].ghost and not s._next.disabled)
	s._toggle("black_widow")
	s._toggle("captain_america")
	# The gallery target can be outside the virtualized first page.
	s._hero_search.text = "tony stark"
	s._apply_hero_filters()
	assert(s._tiles.has("iron_man"))
	s._tiles.iron_man.inspect.emit()
	assert(s._gallery_pending.size() == 12)
	s._close_gallery()
	s._hero_search.text = "does-not-exist"
	s._apply_hero_filters()
	assert(s._random.disabled and not profile.visible and not s._slots[0].ghost)
	s._reset_hero_filters()
	assert(profile.visible and s._slots[0].ghost)
