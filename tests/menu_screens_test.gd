extends SceneTree
## Menu screens: the stage behind them, settings tabs, pause menu and the end of match screen.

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
	assert(s.get_child(0) == s.stage and not s.covered())
	menu.open_rules()
	menu.get_node("RulesScreen").modulate.a = 1.0
	assert(s.covered())
	menu.get_node("RulesScreen").free()
	assert(not s.covered())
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
