extends SceneTree
## Menu screens: menu background, gallery (seasons, heroes and villains, detail
## pages with tilting cards and the reader), settings tabs, pause menu and the
## end of match screen.

const Settings := preload("res://scripts/view/settings/settings_screen.gd")
const Prefs := preload("res://scripts/view/settings/table_preferences.gd")


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.next_gauntlet = {}
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames()
	var s = scene._selection
	var menu: Control = s.get_node("MainMenu")
	# The stage lies behind everything, and rests while a screen of its own covers it.
	assert(menu.get_child(0) == menu.stage and not menu._covered())
	menu.open_rules()
	menu.get_node("RulesScreen").modulate.a = 1.0
	assert(menu._covered())
	menu.get_node("RulesScreen").free()
	assert(not menu._covered())
	# Gallery from the main menu: grid, seasons, villains, detail and back.
	menu._gallery()
	var g: Control = s._gallery
	assert(g != null and menu.visible and g.get_index() == s.get_child_count() - 1)
	# Only the rows in view are built; scrolling builds the rest.
	var all_heroes: Array = g._ids(false, "")
	assert(g.shown_ids == all_heroes and g.tiles.has(all_heroes[0]) and g.tiles.size() < all_heroes.size())
	await _frames()
	g._scroll.scroll_vertical = int(g._grid.custom_minimum_size.y)
	await _frames()
	g._build_visible()
	assert(g.tiles.has(all_heroes.back()))
	# Let the portraits requested by the scroll finish loading.
	await create_timer(1.5).timeout
	assert(g.season_buttons.size() == 3 and g.season_buttons[0].button_pressed)
	g.season_buttons[1].pressed.emit()
	assert(g.season == "Season 1" and g.shown_ids.size() == g._ids(false, "Season 1").size())
	g.season_buttons[2].pressed.emit()
	assert(g.season == "Season 2" and g.shown_ids.size() == 41 and g.shown_ids.has("logan") and g.shown_ids.has("the_thing"))
	g.season_buttons[1].pressed.emit()
	assert(RosterCatalog.season({"season": "Season 2"}) == "Season 2" and RosterCatalog.season({}) == "Season 1")
	g._search.text = "iron"
	g._search.text_changed.emit("iron")
	assert(g.tiles.has("iron_man") and not g.tiles.has("hulk"))
	g.kind_buttons[1].pressed.emit()
	await _frames()
	assert(g.villains and g.tiles.has("ultron") and not g.tiles.has("iron_man"))
	g.open("ultron", 0, true)
	assert(s._page == g.page and s._page.get_child_count() == 12 and not g._browse.visible)
	g.back()
	assert(g._browse.visible and s._page == null and s._gallery_pending.is_empty())
	g.open("captain_america", 1, true)
	assert(s._gallery_pending.size() == 12)
	for i in 12:
		s._pump_gallery()
	var cards: Array = s._page.get_children()
	assert(cards.all(func(c: Control) -> bool: return c.texture != null))
	var special: Control = null
	for card in cards:
		if not str(card.text).is_empty():
			special = card
	assert(special != null and not str(special.title).is_empty())
	special._enter()
	await _frames()
	assert(g._reader.visible and special.z_index > 0)
	special._leave()
	assert(not g._reader.visible)
	g.open("captain_america", 2, true)
	assert(s._page.get_child_count() == 0 and g._placeholder.visible)
	g.open("invisible_woman", 3, true)
	assert(s._gallery_pending.size() == 1 and not g._placeholder.visible)
	s._pump_gallery()
	assert(s._page.get_child(0).texture.resource_path.ends_with("/teams/fantastic_four.png"))
	g.open("doctor_doom", 3, true)
	assert(s._gallery_pending.size() == 2)
	s._pump_gallery()
	assert(s._page.get_child(0).texture.resource_path.ends_with("/tokens/doombot.svg"))
	g.back()
	g.back()
	await _frames()
	assert(s._gallery == null and menu.visible)
	# Settings: every tab builds; table preferences are written.
	var before := Prefs.load_all()
	var screen: Control = Settings.open(s)
	for tab in Settings.TABS.size():
		screen.open_tab(tab)
		assert(screen.tab_index == tab and screen.tabs[tab].button_pressed)
	screen.open_tab(3)
	var park: Button = screen.find_child("Park", true, false)
	park.button_pressed = not before.park
	assert(Prefs.load_all().park == not before.park)
	park.button_pressed = before.park
	screen.close()
	await create_timer(0.3).timeout
	assert(not is_instance_valid(screen) or screen.is_queued_for_deletion())
	scene.queue_free()
	await _frames()
	# A match: pause menu, settings reach the HUD, end of match screen.
	preload("res://tests/base_match.gd").prepare(root)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = 16
	root.add_child(main)
	await _frames()
	var hud: Hud = main.hud
	hud.banner.finish()
	hud.open_pause()
	var pause: Control = hud.pause_menu
	assert(is_instance_valid(pause) and pause.visible and pause.find_child("Speichern", true, false) != null)
	pause._settings()
	var settings: Control = hud.get_node("SettingsScreen")
	assert(settings.hud == hud)
	var traffic := hud.traffic_enabled
	settings.set_preference("traffic", not traffic)
	assert(hud.traffic_enabled == not traffic)
	settings.set_preference("traffic", traffic)
	settings.queue_free()
	pause._leave()
	assert(is_instance_valid(pause._confirm) and pause._confirm.find_child("SPEICHERNBEENDEN", true, false) != null)
	pause.close()
	await create_timer(0.3).timeout
	assert(not is_instance_valid(hud.pause_menu))
	var game: GameController = main.game
	game.damage_villain(game.villain.health)
	game.process()
	hud.refresh()
	assert(game.won and hud._overlay.visible)
	await _frames(4)
	var end: Control = hud._overlay
	assert(end.report.xp > 0 and end.next_button != null and end.level_label != null)
	hud.open_pause()
	assert(not is_instance_valid(hud.pause_menu))
	main.queue_free()
	await _frames()
	print("MENU_SCREENS_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
