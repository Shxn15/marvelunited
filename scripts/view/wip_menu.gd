extends RefCounted
## The two ways to switch the WIP improvements: a submenu of the in-game gear menu
## and a dialog opened from the options (main menu and in game). Both edit
## WipSettings, so each one shows the other's changes.

const SelectionLayout := preload("res://scripts/view/selection_layout.gd")
const ID_FEATURE := 700
const ID_PLAY := 760
const ID_ALL_ON := 790
const ID_ALL_OFF := 791


## Adds "WIP-Einstellungen" as a submenu item with the given id to `parent`.
static func add_submenu(parent: PopupMenu, id: int) -> PopupMenu:
	var menu := PopupMenu.new()
	menu.name = "WipMenu"
	HudSkin.menu(menu)
	menu.hide_on_checkable_item_selection = false
	for i in WipSettings.FEATURES.size():
		var feature: Dictionary = WipSettings.FEATURES[i]
		var title := "%d · %s" % [i + 1, feature.label]
		if feature.key == WipSettings.PLAY_ANIMATION:
			for m in WipSettings.PLAY_MODES.size():
				var mode: String = WipSettings.PLAY_MODES[m]
				menu.add_radio_check_item("%s · %s" % [title, WipSettings.PLAY_MODE_LABELS[mode]], ID_PLAY + m)
				menu.set_item_tooltip(menu.item_count - 1, feature.hint)
		else:
			menu.add_check_item(title, ID_FEATURE + i)
			menu.set_item_tooltip(menu.item_count - 1, feature.hint)
	menu.add_separator()
	menu.add_item("Alle an", ID_ALL_ON)
	menu.add_item("Alle aus", ID_ALL_OFF)
	menu.id_pressed.connect(func(item: int) -> void:
		press(item)
		sync(menu))
	menu.about_to_popup.connect(func() -> void: sync(menu))
	sync(menu)
	parent.add_submenu_node_item("WIP-Einstellungen", menu, id)
	return menu


## Applies one submenu item.
static func press(item: int) -> void:
	if item == ID_ALL_ON or item == ID_ALL_OFF:
		WipSettings.set_all(item == ID_ALL_ON)
	elif item >= ID_PLAY and item < ID_PLAY + WipSettings.PLAY_MODES.size():
		WipSettings.set_play_mode(WipSettings.PLAY_MODES[item - ID_PLAY])
	elif item >= ID_FEATURE and item < ID_FEATURE + WipSettings.FEATURES.size():
		var key: String = WipSettings.FEATURES[item - ID_FEATURE].key
		WipSettings.set_enabled(key, not WipSettings.enabled(key))


static func sync(menu: PopupMenu) -> void:
	for i in WipSettings.FEATURES.size():
		var index := menu.get_item_index(ID_FEATURE + i)
		if index >= 0:
			menu.set_item_checked(index, WipSettings.enabled(WipSettings.FEATURES[i].key))
	for m in WipSettings.PLAY_MODES.size():
		menu.set_item_checked(menu.get_item_index(ID_PLAY + m), WipSettings.play_mode() == WipSettings.PLAY_MODES[m])


static func show_dialog(parent: Node) -> void:
	if parent.has_node("WipSettingsDialog"):
		return
	var dialog := AcceptDialog.new()
	dialog.name = "WipSettingsDialog"
	dialog.title = "WIP-Einstellungen"
	dialog.exclusive = true
	HudSkin.dialog(dialog)
	# The HUD typeface drops text after a sharp s, so button captions avoid it.
	dialog.get_ok_button().text = "SCHLIESSEN"
	parent.add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 600
	column.add_theme_constant_override("separation", 6)
	dialog.add_child(column)
	var intro := Label.new()
	intro.text = "Experimentelle Verbesserungen fürs Spielgefühl. Aus = bisheriges Verhalten. Die Auswahl wird gespeichert und gilt sofort."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping label needs its width up front, or the dialog grows off screen.
	intro.custom_minimum_size.x = 600
	intro.add_theme_font_size_override("font_size", 15)
	column.add_child(intro)
	column.add_child(HSeparator.new())
	var checks := {}
	var modes: Array[CheckBox] = []
	for i in WipSettings.FEATURES.size():
		var feature: Dictionary = WipSettings.FEATURES[i]
		var title := "%d · %s" % [i + 1, feature.label]
		if feature.key == WipSettings.PLAY_ANIMATION:
			var row := HBoxContainer.new()
			row.tooltip_text = feature.hint
			row.add_theme_constant_override("separation", 14)
			column.add_child(row)
			var name_label := Label.new()
			name_label.text = title
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.mouse_filter = Control.MOUSE_FILTER_PASS
			name_label.tooltip_text = feature.hint
			row.add_child(name_label)
			var group := ButtonGroup.new()
			for mode in WipSettings.PLAY_MODES:
				var radio := CheckBox.new()
				radio.text = WipSettings.PLAY_MODE_LABELS[mode]
				radio.button_group = group
				radio.tooltip_text = feature.hint
				radio.add_theme_icon_override("radio_checked", HudSkin.art("radio_on_normal"))
				radio.add_theme_icon_override("radio_unchecked", HudSkin.art("radio_off_normal"))
				radio.toggled.connect(func(on: bool) -> void:
					if on:
						WipSettings.set_play_mode(mode))
				row.add_child(radio)
				modes.append(radio)
			continue
		var check := CheckButton.new()
		SelectionLayout.style_check(check)
		check.text = title
		check.tooltip_text = feature.hint
		check.toggled.connect(func(on: bool) -> void: WipSettings.set_enabled(feature.key, on))
		column.add_child(check)
		checks[feature.key] = check
	var refresh := func() -> void:
		for key in checks:
			checks[key].set_pressed_no_signal(WipSettings.enabled(key))
		for m in modes.size():
			modes[m].set_pressed_no_signal(WipSettings.play_mode() == WipSettings.PLAY_MODES[m])
	refresh.call()
	column.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	for on in [true, false]:
		var button := Button.new()
		button.text = "ALLE AN" if on else "ALLE AUS"
		button.custom_minimum_size = Vector2(150, 44)
		HudSkin.button(button, "btn_paper", 16, HudSkin.INK)
		button.pressed.connect(func() -> void:
			WipSettings.set_all(on)
			refresh.call())
		actions.add_child(button)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	preload("res://scripts/view/game_options.gd").fit_after_layout(dialog)
