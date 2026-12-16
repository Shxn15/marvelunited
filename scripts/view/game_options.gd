extends RefCounted
## Shared display/audio settings for the menu and in-game HUD.
const DisplayPreferences := preload("res://scripts/view/display_preferences.gd")

static func show_settings(parent: Node) -> void:
	if parent.has_node("GameOptionsDialog"):
		return
	var dialog := AcceptDialog.new()
	dialog.name = "GameOptionsDialog"
	dialog.title = "Anzeige und Audio"
	dialog.exclusive = true
	HudSkin.dialog(dialog)
	# The HUD typeface drops text after a sharp s, so the caption avoids it.
	dialog.get_ok_button().text = "ÜBERNEHMEN & SCHLIESSEN"
	parent.add_child(dialog)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 440
	content.add_theme_constant_override("separation", 10)
	dialog.add_child(content)
	var window: Window = parent.get_tree().root
	var screen := window.current_screen
	var saved := DisplayPreferences.load_preferences()
	var is_fullscreen := window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	_add_label(content, "ANZEIGE")
	var mode := OptionButton.new()
	mode.add_item("Fenstermodus")
	mode.add_item("Vollbild")
	mode.select(1 if is_fullscreen else 0)
	content.add_child(mode)
	var resolution_label := _add_label(content, "")
	var resolution := OptionButton.new()
	content.add_child(resolution)
	var hint := _add_label(content, "")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Wrapping labels need their width up front, or the dialog grows off screen.
	hint.custom_minimum_size.x = 440
	hint.add_theme_font_size_override("font_size", 14)
	var remembered: Vector2i = saved.get("resolution", Vector2i.ZERO)
	var refresh := func(index: int, preferred: Vector2i):
		var fullscreen := index == 1
		resolution_label.text = "3D-Renderauflösung" if fullscreen else "Fensterauflösung"
		var limit := DisplayServer.screen_get_size(screen) if fullscreen else DisplayPreferences.window_limit(screen)
		var current := window.size if not is_fullscreen else Vector2i(1600,900)
		var choices := DisplayPreferences.resolutions(limit, current, fullscreen)
		resolution.clear()
		for value: Vector2i in choices:
			resolution.add_item("Nativ (Monitorauflösung)" if value == Vector2i.ZERO else "%d × %d" % [value.x, value.y])
			resolution.set_item_metadata(resolution.item_count - 1, value)
		var selected := choices.find(preferred)
		if selected == -1:
			selected = choices.find(current) if not fullscreen else 0
		resolution.select(selected if selected >= 0 else choices.size() - 1)
		hint.text = "Vollbild bleibt in Monitorauflösung; nur die 3D-Szene wird skaliert (bei anderem Seitenverhältnis ungefähr)." if fullscreen else "Die Fenstergröße wird beim Übernehmen angepasst."
	refresh.call(mode.selected, remembered if not saved.is_empty() else (Vector2i.ZERO if is_fullscreen else window.size))
	mode.item_selected.connect(func(index: int): refresh.call(index, Vector2i.ZERO if index == 1 else Vector2i(1600,900)))
	content.add_child(HSeparator.new())
	_add_label(content, "AUDIO")
	var music = parent.get_node_or_null("/root/MusicManager")
	if music != null:
		_volume_slider(content, "Musik", music.music_volume, func(value: float): music.set_music_volume(value))
	var session := ReleaseSessionService.lookup(parent)
	if session != null:
		_volume_slider(content, "Soundeffekte", session.sound_volume * 100.0, func(value: float): session.set_sound_volume(value / 100.0))
	if music != null:
		var track := _add_label(content, "")
		track.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		track.custom_minimum_size.x = 440
		track.text = _track_text(music.current_track_name())
		var update_track := func(name: String):
			if is_instance_valid(track):
				track.text = _track_text(name)
		music.track_changed.connect(update_track)
		dialog.tree_exiting.connect(func():
			if is_instance_valid(music) and music.track_changed.is_connected(update_track):
				music.track_changed.disconnect(update_track))
		var actions := HBoxContainer.new()
		content.add_child(actions)
		var skip := Button.new()
		skip.text = "Nächster Song"
		skip.pressed.connect(func(): music.skip_track())
		actions.add_child(skip)
		var folder := Button.new()
		folder.text = "Musikordner öffnen"
		folder.pressed.connect(func(): music.open_music_folder())
		actions.add_child(folder)
	content.add_child(HSeparator.new())
	_add_label(content, "WIP")
	var wip := Button.new()
	wip.name = "WipSettingsButton"
	wip.text = "WIP-Einstellungen …"
	wip.tooltip_text = "Experimentelle Verbesserungen einzeln ein- und ausschalten."
	wip.pressed.connect(func(): preload("res://scripts/view/wip_menu.gd").show_dialog(dialog))
	content.add_child(wip)
	dialog.confirmed.connect(func():
		if resolution.selected >= 0:
			var value: Vector2i = resolution.get_item_metadata(resolution.selected)
			DisplayPreferences.apply(window, mode.selected == 1, value)
			if DisplayPreferences.save_preferences(mode.selected == 1, value) != OK:
				push_warning("Anzeigeeinstellungen konnten nicht gespeichert werden.")
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	# Labels report their final height only after the first layout pass.
	fit_after_layout(dialog)


## Shrinks a dialog to its content once the content was laid out and centres it again.
static func fit_after_layout(dialog: Window) -> void:
	(func() -> void:
		if is_instance_valid(dialog):
			dialog.reset_size()
			dialog.move_to_center()).call_deferred()


static func _add_label(parent: Control, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label


static func _track_text(name: String) -> String:
	return "Läuft gerade: " + name if not name.is_empty() else "Keine Musikdatei gefunden"


static func _volume_slider(parent: Control, title: String, initial: float, setter: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var name_label := _add_label(row, title)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var percent := _add_label(row, "%d%%" % roundi(initial))
	var slider := HSlider.new()
	HudSkin.slider(slider)
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.set_value_no_signal(initial)
	parent.add_child(slider)
	slider.value_changed.connect(func(value: float):
		percent.text = "%d%%" % roundi(value)
		setter.call(value))
