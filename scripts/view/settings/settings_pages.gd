extends RefCounted
## The pages of the settings screen. Each builds its rows into `body`
## (816 × 496) and writes changes through the owning screen.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const UI := preload("res://scripts/view/settings/settings_kit.gd")
const Display := preload("res://scripts/view/display_preferences.gd")
const Prefs := preload("res://scripts/view/settings/table_preferences.gd")
const RIGHT := 440.0
const WIDTH := 816.0


static func display(screen: Control, body: Control) -> void:
	var window: Window = screen.get_tree().root
	var monitor := window.current_screen
	var saved := Display.load_preferences()
	var is_fullscreen := window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	var state := {"fullscreen": is_fullscreen}
	var mode_row := UI.row(body, 0, "Darstellung", "Fenster oder ganzer Bildschirm", WIDTH)
	var size_row := UI.row(body, UI.ROW_H, "Auflösung", "", WIDTH)
	var resolution := UI.option(size_row, Rect2(RIGHT, 14, 330, 46))
	resolution.name = "Resolution"
	var hint := Kit.body(body, "", Rect2(24, UI.ROW_H * 2 + 14, 520, 60), 14)
	var fill := func(preferred: Vector2i) -> void:
		var fullscreen: bool = state.fullscreen
		var limit := DisplayServer.screen_get_size(monitor) if fullscreen else Display.window_limit(monitor)
		var current := window.size if not is_fullscreen else Vector2i(1600, 900)
		var choices := Display.resolutions(limit, current, fullscreen)
		resolution.clear()
		for value: Vector2i in choices:
			resolution.add_item("Nativ (Monitor)" if value == Vector2i.ZERO else "%d × %d" % [value.x, value.y])
			resolution.set_item_metadata(resolution.item_count - 1, value)
		var selected := choices.find(preferred)
		if selected == -1:
			selected = choices.find(current) if not fullscreen else 0
		resolution.select(selected if selected >= 0 else choices.size() - 1)
		hint.text = "Vollbild nutzt die Monitorauflösung; die Auswahl skaliert nur die 3D-Szene." if fullscreen else "Die Fenstergröße ändert sich beim Übernehmen."
	var remembered: Vector2i = saved.get("resolution", Vector2i.ZERO)
	fill.call(remembered if not saved.is_empty() else (Vector2i.ZERO if is_fullscreen else window.size))
	UI.segments(mode_row, Rect2(RIGHT, 14, 330, 46), ["FENSTER", "VOLLBILD"], 1 if is_fullscreen else 0, func(i: int) -> void:
		state.fullscreen = i == 1
		fill.call(Vector2i.ZERO if i == 1 else Vector2i(1600, 900)))
	var apply := Kit.button(body, "ÜBERNEHMEN", Rect2(WIDTH - 260, UI.ROW_H * 2 + 16, 230, 52), 19, "ruby")
	apply.name = "Apply"
	var done := Kit.label(body, "", Rect2(WIDTH - 260, UI.ROW_H * 2 + 72, 230, 26), 16, Kit.GOLD, null, true)
	apply.pressed.connect(func() -> void:
		if resolution.selected < 0:
			return
		var value: Vector2i = resolution.get_item_metadata(resolution.selected)
		Display.apply(window, state.fullscreen, value)
		if Display.save_preferences(state.fullscreen, value) != OK:
			push_warning("Anzeigeeinstellungen konnten nicht gespeichert werden.")
		done.text = "✓ ÜBERNOMMEN"
		done.modulate.a = 1.0
		done.create_tween().tween_property(done, "modulate:a", 0.0, 0.6).set_delay(1.4))


static func audio(screen: Control, body: Control) -> void:
	var music = screen.get_node_or_null("/root/MusicManager")
	var session := ReleaseSessionService.lookup(screen)
	var y := 0.0
	if music != null:
		var r := UI.row(body, y, "Musik", "Lautstärke der Hintergrundmusik", WIDTH)
		UI.slider(r, Rect2(RIGHT, 14, 340, 46), music.music_volume, 0, 100, 1, UI.percent, func(v: float) -> void: music.set_music_volume(v)).name = "Music"
		y += UI.ROW_H
	if session != null:
		var r := UI.row(body, y, "Soundeffekte", "Klicks, Treffer und Einblendungen", WIDTH)
		UI.slider(r, Rect2(RIGHT, 14, 340, 46), session.sound_volume * 100.0, 0, 100, 1, UI.percent, func(v: float) -> void: session.set_sound_volume(v / 100.0)).name = "Effects"
		y += UI.ROW_H
	if music == null:
		return
	var now := Kit.box(body, Rect2(20, y + 22, WIDTH - 40, 150), Kit.PANEL, Color(Kit.RIM, 0.5), 12)
	Kit.heading(now, "LÄUFT GERADE", Vector2(20, 16))
	var track := Kit.label(now, "", Rect2(22, 50, WIDTH - 84, 34), 24, Kit.WHITE)
	track.clip_text = true
	track.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var show_track := func(title: String) -> void:
		if is_instance_valid(track):
			track.text = title if not title.is_empty() else "Keine Musikdatei gefunden"
	show_track.call(music.current_track_name())
	music.track_changed.connect(show_track)
	body.tree_exiting.connect(func() -> void:
		if is_instance_valid(music) and music.track_changed.is_connected(show_track):
			music.track_changed.disconnect(show_track))
	Kit.button(now, "NÄCHSTER SONG", Rect2(20, 92, 220, 44), 16).pressed.connect(func() -> void: music.skip_track())
	Kit.button(now, "MUSIKORDNER ÖFFNEN", Rect2(252, 92, 260, 44), 16, "flat").pressed.connect(func() -> void: music.open_music_folder())


static func camera(screen: Control, body: Control) -> void:
	var prefs := Prefs.load_all()
	var r := UI.row(body, 0, "Drehen mit der Maus", "Wie schnell die Kamera der Maus folgt", WIDTH)
	UI.slider(r, Rect2(RIGHT, 14, 340, 46), prefs.rotation, 0.25, 3.0, 0.05, UI.factor, func(v: float) -> void: screen.set_preference("rotation", v)).name = "Rotation"
	r = UI.row(body, UI.ROW_H, "Bewegen mit WASD", "Tempo beim Verschieben über das Brett", WIDTH)
	UI.slider(r, Rect2(RIGHT, 14, 340, 46), prefs.pan, 0.25, 3.0, 0.05, UI.factor, func(v: float) -> void: screen.set_preference("pan", v)).name = "Pan"
	r = UI.row(body, UI.ROW_H * 2, "Dynamische Kamera", "Folgt dem Geschehen von selbst (experimentell)", WIDTH)
	UI.switch(r, Rect2(RIGHT, 18, 200, 38), prefs.dynamic, func(on: bool) -> void: screen.set_preference("dynamic", on)).name = "Dynamic"
	Kit.body(body, "Die Kamera blickt immer mit ruhiger 25-Grad-Perspektive auf den Tisch.", Rect2(24, UI.ROW_H * 3 + 18, 700, 24), 14, Color(Kit.PALE, 0.8))


static func table(screen: Control, body: Control) -> void:
	var prefs := Prefs.load_all()
	var maps: Array = ContentDB.new()._load_dir(ContentDB.DATA_ROOT + "/maps").values()
	maps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.name) < str(b.name))
	var r := UI.row(body, 0, "Stadtkarte", "3D-Karte unter dem Spielbrett (gilt ab der nächsten Partie)", WIDTH)
	UI.switch(r, Rect2(RIGHT, 18, 200, 38), prefs.park, func(on: bool) -> void: screen.set_preference("park", on)).name = "Park"
	var y := UI.ROW_H
	if maps.size() > 1:
		r = UI.row(body, y, "Welche Karte", "Neue Karten liegen in data/maps", WIDTH)
		var choice := UI.option(r, Rect2(RIGHT, 14, 330, 46))
		choice.name = "Map"
		for m: Dictionary in maps:
			choice.add_item(str(m.name))
			choice.set_item_metadata(choice.item_count - 1, str(m.id))
			if str(m.id) == prefs.map:
				choice.select(choice.item_count - 1)
		choice.item_selected.connect(func(i: int) -> void: screen.set_preference("map", choice.get_item_metadata(i)))
		y += UI.ROW_H
	elif maps.size() == 1:
		Kit.body(r, str(maps[0].name), Rect2(RIGHT + 210, 26, 160, 24), 14)
	r = UI.row(body, y, "Autos fahren", "Verkehr auf den Straßen der Stadtkarte", WIDTH)
	UI.switch(r, Rect2(RIGHT, 18, 200, 38), prefs.traffic, func(on: bool) -> void: screen.set_preference("traffic", on)).name = "Traffic"


## The play aids (WipSettings.FEATURES).
static func aids(_screen: Control, body: Control) -> void:
	_switches(body, WipSettings.FEATURES)


## The feel of cards, figures and actions (WipSettings.FEEL).
static func feel(_screen: Control, body: Control) -> void:
	_switches(body, WipSettings.FEEL)


## One switch for each improvement, the play animation as three steps.
static func _switches(body: Control, features: Array) -> void:
	var scroll := Kit.scroll(body, Rect2(0, 0, WIDTH - 8, 420))
	scroll.name = "AidsScroll"
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.custom_minimum_size = Vector2(WIDTH - 30, UI.ROW_H * features.size())
	scroll.add_child(list)
	var switches := {}
	var speeds: Array[Button] = []
	for i in features.size():
		var feature: Dictionary = features[i]
		var r := UI.row(list, i * UI.ROW_H, feature.label, feature.hint, WIDTH - 30)
		r.tooltip_text = feature.hint
		if feature.key == WipSettings.PLAY_ANIMATION:
			var modes: Array = WipSettings.PLAY_MODES
			var captions: Array = modes.map(func(m: String) -> String: return str(WipSettings.PLAY_MODE_LABELS[m]).to_upper())
			speeds = UI.segments(r, Rect2(RIGHT, 16, 330, 42), captions, modes.find(WipSettings.play_mode()), func(m: int) -> void:
				WipSettings.set_play_mode(modes[m]))
			for b in speeds:
				b.name = "Speed%d" % speeds.find(b)
			continue
		var key: String = feature.key
		var s := UI.switch(r, Rect2(RIGHT, 18, 200, 38), WipSettings.enabled(key), func(on: bool) -> void: WipSettings.set_enabled(key, on))
		s.name = "Aid_" + key
		switches[key] = s
	var refresh := func() -> void:
		for key in switches:
			var s: Button = switches[key]
			s.set_pressed_no_signal(WipSettings.enabled(key))
			s.animate(s.button_pressed)
		var mode: int = WipSettings.PLAY_MODES.find(WipSettings.play_mode())
		for m in speeds.size():
			speeds[m].set_pressed_no_signal(m == mode)
			Kit.Draft.style(speeds[m], 16, "gold" if m == mode else "flat")
	for on in [true, false]:
		var b := Kit.button(body, "ALLE AN" if on else "ALLE AUS", Rect2(20 + (0 if on else 190), 436, 176, 48), 17, "" if on else "flat")
		b.name = "AllOn" if on else "AllOff"
		b.pressed.connect(func() -> void:
			WipSettings.set_all(on, features)
			refresh.call())
	Kit.body(body, "Aus = bisheriges Verhalten.", Rect2(400, 450, 380, 22), 13, Color(Kit.PALE, 0.7))
