extends SceneTree
## WIP improvements (WipSettings): switches, saved choice, menus and each improvement
## on and off. Off must keep the previous behaviour.
## godot --headless --path . --script res://tests/wip_features_test.gd

const Fixture := preload("res://tests/base_match.gd")
const WipMenu := preload("res://scripts/view/wip_menu.gd")
const TEST_PATH := "user://wip_settings_test.cfg"

var main: Node
var hud: Hud
var board: BoardView
var g: GameController


func _initialize() -> void:
	run.call_deferred()


func _click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = pos
		root.push_input(button, true)


func _start(seed_value := 16) -> void:
	Fixture.prepare(root)
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = seed_value
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await process_frame
	await process_frame
	hud.banner.finish()


func _stop() -> void:
	main.queue_free()
	await process_frame


func _check_settings() -> void:
	assert(not WipSettings.persist, "Scripted runs must never write the player's choice.")
	WipSettings.use_defaults()
	for feature in WipSettings.FEATURES:
		assert(WipSettings.enabled(feature.key))
	assert(WipSettings.play_mode() == WipSettings.PLAY_FULL)
	var seen: Array[String] = []
	var listener := func(key: String) -> void: seen.append(key)
	WipSettings.notifier.changed.connect(listener)
	WipSettings.set_enabled(WipSettings.DISCARD, false)
	WipSettings.set_enabled(WipSettings.DISCARD, false)
	assert(not WipSettings.enabled(WipSettings.DISCARD) and seen == [WipSettings.DISCARD])
	WipSettings.set_play_mode(WipSettings.PLAY_FAST)
	assert(WipSettings.play_mode() == WipSettings.PLAY_FAST and WipSettings.enabled(WipSettings.PLAY_ANIMATION))
	WipSettings.set_play_mode(WipSettings.PLAY_OFF)
	assert(not WipSettings.enabled(WipSettings.PLAY_ANIMATION))
	WipSettings.notifier.changed.disconnect(listener)
	# The saved choice survives a restart and ignores unknown values.
	var values := WipSettings.defaults()
	values[WipSettings.UNDO] = false
	values[WipSettings.PLAY_ANIMATION] = WipSettings.PLAY_FAST
	assert(WipSettings.save_values(values, TEST_PATH) == OK)
	var loaded := WipSettings.load_values(TEST_PATH)
	assert(not loaded[WipSettings.UNDO] and loaded[WipSettings.DISCARD])
	assert(loaded[WipSettings.PLAY_ANIMATION] == WipSettings.PLAY_FAST)
	values[WipSettings.PLAY_ANIMATION] = "sideways"
	WipSettings.save_values(values, TEST_PATH)
	assert(WipSettings.load_values(TEST_PATH)[WipSettings.PLAY_ANIMATION] == WipSettings.PLAY_FULL)
	assert(WipSettings.load_values("user://missing_wip.cfg") == WipSettings.defaults())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	WipSettings.use_defaults(false)
	for feature in WipSettings.FEATURES:
		assert(not WipSettings.enabled(feature.key))
	WipSettings.use_defaults()


func _check_menus() -> void:
	var gear: PopupMenu = hud._camera_menu
	var index := gear.get_item_index(60)
	assert(index >= 0 and gear.get_item_text(index) == "WIP-Einstellungen")
	var menu: PopupMenu = gear.get_node("WipMenu")
	# 11 switches, 3 speeds for the play animation, "all on" and "all off".
	assert(menu.item_count == 11 + 3 + 1 + 2)
	WipMenu.press(WipMenu.ID_FEATURE + 2)
	assert(not WipSettings.enabled(WipSettings.COUNTDOWN))
	WipMenu.sync(menu)
	assert(not menu.is_item_checked(menu.get_item_index(WipMenu.ID_FEATURE + 2)))
	WipMenu.press(WipMenu.ID_PLAY + 1)
	WipMenu.sync(menu)
	assert(WipSettings.play_mode() == WipSettings.PLAY_FAST)
	assert(menu.is_item_checked(menu.get_item_index(WipMenu.ID_PLAY + 1)))
	assert(not menu.is_item_checked(menu.get_item_index(WipMenu.ID_PLAY)))
	WipMenu.press(WipMenu.ID_ALL_OFF)
	assert(not WipSettings.enabled(WipSettings.SUMMARY) and WipSettings.play_mode() == WipSettings.PLAY_OFF)
	WipMenu.press(WipMenu.ID_ALL_ON)
	assert(WipSettings.enabled(WipSettings.COUNTDOWN) and WipSettings.play_mode() == WipSettings.PLAY_FULL)
	# The options dialog opens the same switches as a dialog.
	preload("res://scripts/view/game_options.gd").show_settings(hud)
	await process_frame
	var options: AcceptDialog = hud.get_node("GameOptionsDialog")
	var open: Button = options.find_child("WipSettingsButton", true, false)
	open.pressed.emit()
	await process_frame
	var dialog: AcceptDialog = options.get_node("WipSettingsDialog")
	var checks := dialog.find_children("*", "CheckButton", true, false)
	assert(checks.size() == 11)
	var first: CheckButton = checks[0]
	assert(first.button_pressed and first.text.begins_with("1 · "))
	first.button_pressed = false
	assert(not WipSettings.enabled(WipSettings.DISCARD))
	var speeds := dialog.find_children("*", "CheckBox", true, false)
	assert(speeds.size() == 3 and speeds[0].button_pressed and speeds[0].button_group == speeds[2].button_group)
	speeds[2].button_pressed = true
	assert(WipSettings.play_mode() == WipSettings.PLAY_OFF and not speeds[0].button_pressed)
	options.queue_free()
	await process_frame
	WipSettings.use_defaults()


func run() -> void:
	_check_settings()
	await _start()
	await _check_menus()
	await _stop()
	print("WIP_FEATURES_OK")
	quit()
