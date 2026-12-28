extends "res://tests/wip_scene.gd"
## WIP "Fenster aus Glas" and "Zugende als Überraschung": what the window of a place shows, that
## the effect at the end of the turn stays unknown until the first threat is gone, the note beside
## the place, and the older window without the switch.

const Older := preload("res://scripts/view/location_inspector.gd")


func run() -> void:
	await _start()
	_check_window()
	_check_secret()
	await _check_note()
	_check_places()
	_check_switches()
	hud.hide_location(-1)
	await _stop()
	print("GLASS_WINDOW_OK")
	quit()


func _window(index: int) -> LocationGlass:
	hud.hide_location(-1)
	hud.show_location(index)
	return hud._tooltip as LocationGlass


func _texts(node: Node) -> String:
	var all := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		all.append(label.text)
	for label: RichTextLabel in node.find_children("*", "RichTextLabel", true, false):
		all.append(label.get_parsed_text())
	return "\n".join(all)


func _check_window() -> void:
	var loc: LocationState = g.locations[0]
	loc.tokens = [Sym.CIVILIAN, Sym.THUG]
	var window := _window(0)
	assert(window != null and window.visible and window.z_index == 55)
	assert(window.size.x < 520.0 and window.size.y < 800.0)
	# The first warning in a new window does not blow it up, and a bomb is named.
	loc.bombs = 1
	g.heroes[0].location = 0
	var fresh := LocationGlass.new()
	hud._root.add_child(fresh)
	fresh.present(g, loc)
	assert(fresh.warning.visible and fresh.size.y < 800.0 and "Zeitbombe" in _texts(fresh))
	fresh.free()
	loc.bombs = 0
	var texts := _texts(window)
	assert(loc.name.to_upper() in texts and loc.threat.name.to_upper() in texts and loc.threat.text in texts)
	assert(("%d PLÄTZE FREI" % loc.free_slots() if loc.free_slots() != 1 else "1 PLATZ FREI") in texts)
	# Two tokens, the threat, and every symbol that lies on it.
	assert(window._tokens._floaters.size() == 3)
	for floater: FloatTokens.Floater in window._tokens._floaters:
		assert(floater.anchor.self_modulate.a == 0.0 and floater.anchor.size.x > 20.0)
	loc.tokens = []
	loc.tokens.resize(loc.slots)
	loc.tokens.fill(Sym.THUG)
	assert("VOLL" in _texts(_window(0)))
	# A henchman shows its life, any other threat its fields.
	for other: LocationState in g.locations:
		if other.has_active_threat() and other.threat.henchman:
			assert("%d/%d" % [other.threat.remaining_health(), int(other.threat.requirements.values().front())] in _texts(_window(other.index)))


func _check_secret() -> void:
	for loc: LocationState in g.locations:
		assert(loc.has_active_threat() and EndSecrets.hides(loc))
		var texts := _texts(_window(loc.index))
		assert("? ? ?" in texts and not loc.end_of_turn_text in texts, loc.name)
	var loc: LocationState = g.locations[1]
	var threat := loc.threat
	loc.threat = null
	hud.refresh()
	assert(not EndSecrets.hides(loc) and loc.end_of_turn_text in _texts(_window(1)))
	# The next threat covers something everyone has seen.
	loc.threat = threat
	hud.refresh()
	assert(not EndSecrets.hides(loc) and loc.end_of_turn_text in _texts(_window(1)))
	# With the window open the threat glides out and the glass follows.
	var window := hud._tooltip as LocationGlass
	loc.threat = null
	hud.refresh()
	assert(window.visible and window._leaving.get_child_count() == 3 and window._threat_rows.is_empty())


## The last symbol on the table brings the note, once.
func _check_note() -> void:
	var loc: LocationState = g.locations.filter(func(l: LocationState) -> bool: return EndSecrets.hides(l) and not l.threat.henchman).front()
	loc.occupied = false
	while loc.threat.is_active():
		loc.threat.contribute(loc.threat.requirements.keys().filter(loc.threat.needs).front())
	hud.refresh()
	main.playback._remove_threat({}, board.location_views[loc.index])
	var note := hud._root.find_child("UnlockNote", true, false) as UnlockNote
	assert(note != null and loc.end_of_turn_text in _texts(note) and note.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	note._process(UnlockNote.GLIDE)
	assert(is_equal_approx(note.modulate.a, 1.0))
	note._process(UnlockNote.studio_profile.hinweis_dauer + UnlockNote.GLIDE)
	assert(note.is_queued_for_deletion())
	await process_frame
	main.playback._remove_threat({}, board.location_views[loc.index])
	assert(hud._root.find_child("UnlockNote", true, false) == null, "Told once.")


## Beside every place there is room between the top bar and the hand.
func _check_places() -> void:
	for loc: LocationState in g.locations:
		var note := UnlockNote.play(hud._root, board, loc)
		note._process(UnlockNote.GLIDE)
		var room := Rect2(0, Hud.TOP_H, hud._root.size.x, hud._root.size.y - Hud.TOP_H - 150.0)
		assert(room.encloses(Rect2(note.position, note.size)), "%s %s" % [loc.name, Rect2(note.position, note.size)])
		note.free()


func _check_switches() -> void:
	WipSettings.set_enabled(WipSettings.END_SURPRISE, false)
	var loc: LocationState = g.locations.filter(func(l: LocationState) -> bool: return l.has_active_threat()).front()
	assert(not EndSecrets.hides(loc) and loc.end_of_turn_text in _texts(_window(loc.index)))
	WipSettings.set_enabled(WipSettings.GLASS_WINDOWS, false)
	hud.show_location(loc.index)
	assert(hud._tooltip is Older and hud._tooltip.visible)
	WipSettings.use_defaults()
	WipSettings.notifier.changed.emit("")
	assert(hud._tooltip is LocationGlass)
