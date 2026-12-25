extends "res://tests/wip_scene.gd"
## WIP "Leiste und Knöpfe aus Glas" and "Kartenstapel in 3D": the rail keeps its nodes and its
## history, glides, opens the villain's window; the end button says what is left; the log keeps
## its sentences in a few words; the decks are as high as their cards; both switches give back
## the old look in the middle of a match.


func run() -> void:
	root.size = Vector2i(1600, 900)
	await _start()
	hud.banner.finish()
	await _check_villain()
	await _check_history()
	await _check_buttons()
	await _check_log()
	_check_words()
	_check_faces()
	await _check_decks()
	await _check_threat()
	await _check_off()
	await _stop()
	print("GLASS_HUD_OK")
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check_villain() -> void:
	var bar := hud.story_bar
	assert(bar.glass != null and not bar.glass.about.visible)
	assert(bar._life.text == "%d/%d" % [g.villain.health, g.villain.max_health] and bar._number.text == "%d %s" % [g.storyline.size(), "KARTE" if g.storyline.size() == 1 else "KARTEN"])
	# A quick pass over the villain opens nothing, resting on him does.
	await _hover(bar.portrait.get_global_rect().get_center())
	await _wait(0.05)
	assert(not bar.glass.about.visible)
	await _wait(BarGlass.OPEN_AFTER + 0.4)
	assert(bar.glass.about.visible and bar.glass.about.get_global_rect().end.y < 900.0)
	await _hover(Vector2(800, 500))
	await _wait(0.4)
	assert(not bar.glass.about.visible)


func _check_history() -> void:
	var bar := hud.story_bar
	var before := g.storyline.size()
	for i in 14 - before:
		g.storyline.append(g.storyline[i % before])
	hud._refresh_villain()
	assert(bar._number.text == "14 KARTEN" and bar.cards.get_child_count() == 6 and bar.cards.get_child(-1).number == 14)
	assert(not bar._prev.disabled and bar._next.disabled)
	# The page is there at once, only the picture glides.
	_click(bar._prev.get_global_rect().get_center())
	assert(bar.cards.get_child(0).number == 8 and not is_zero_approx(bar.glass.glide))
	assert(bar.glass.beside.get_child_count() == 3)
	await _wait(1.0)
	assert(is_zero_approx(bar.glass.glide) and is_equal_approx(bar.cards.position.x, BarGlass.FIRST_X))
	g.storyline.resize(before)
	hud._refresh_villain()
	assert(bar._prev.disabled and bar._next.disabled)


func _check_buttons() -> void:
	_play_card(0)
	await _wait(0.6)
	g.turn.pool = {Sym.MOVE: 1, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	g.turn.spent = {}
	var loc: LocationState = g.locations[g.active_hero().location]
	loc.threat = null
	loc.tokens = []
	hud.refresh()
	await process_frame
	var button := _end_button() as EndGlass
	assert(button != null and button.text == "ZUG BEENDEN")
	assert(button._ready_to_end == (TargetHints.unused(g).is_empty() and hud._end_actions.get_child_count() == 1))
	var ready := EndGlass.turn({}, false)
	var waiting := EndGlass.turn({Sym.ATTACK: 2}, false)
	assert(ready._ready_to_end and not waiting._ready_to_end and waiting._under.text == "NOCH")
	var beside := EndGlass.turn({}, true)
	assert(beside._under.text == "OHNE ORTSAKTION")
	for spare: EndGlass in [ready, waiting, beside]:
		spare.free()
	# Taking back lies beside the button that ends the turn, never on it.
	g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "move")[0])
	await _wait(1.2)
	var undo: Button = _undo_button()
	assert(undo is EndGlass and undo.text == "RÜCKGÄNGIG")
	assert(not undo.get_global_rect().intersects(_end_button().get_global_rect()))
	assert(absf(undo.global_position.y - _end_button().global_position.y) < 1.0)


func _check_log() -> void:
	hud._summary.button_pressed = true
	await process_frame
	var view := hud.log_view as LogGlass
	assert(view != null and view._list.get_child_count() == MatchLog.sections(g.log_lines).size())
	var newest := view._list.get_child(0)
	assert(newest.get_child(0).visible and not newest.get_child(1).visible and newest.get_child(2).visible)
	newest.get_child(0).pressed.emit()
	assert(not newest.get_child(0).visible and newest.get_child(1).visible and not newest.get_child(2).visible)
	newest.get_child(1).pressed.emit()
	assert(newest.get_child(2).visible)
	hud._summary.button_pressed = false


func _check_words() -> void:
	var head := "[b]Zug von Iron Man[/b]"
	var beaten := "  Handlanger in Hala besiegt."
	var entry: MatchLog.Entry = MatchLog.sections([head, beaten, beaten])[0].entries[0]
	assert(entry.brief == "[b]2 Handlanger[/b] besiegt" and entry.where == "Hala")
	var card: MatchLog.Entry = MatchLog.sections([head, "  Iron Man spielt \"Angriff + Angriff\" (Angriff + Angriff) + Symbole von \"X\" (Heldentat)."])[0].entries[0]
	assert(card.shared == 1 and card.gives == {Sym.ATTACK: 2})
	var plan := MatchLog.sections(["[b]Schurkenzug:[/b] Ultron spielt \"Masterplan 3\".", "  +1 Zivilist in Hala.", "  +2 Zivilist in Asgard."])
	assert(plan[0].entries[0].brief == "Spielt einen Masterplan")
	var merged := LogGlass._merged(plan[0].entries)
	assert(merged.size() == 2 and merged[1].brief == "[b]3 Zivilisten[/b] erscheinen" and merged[1].where == "Hala  ·  Asgard ×2")


## Every villain has a measured face, and it fits into the rail as a whole.
func _check_faces() -> void:
	for id: String in g.db.villains:
		var path := TableStyle.selection_portrait_path(id, false)
		var art: Texture2D = load(path) if not path.is_empty() and not path.ends_with(".tres") else TableStyle.portrait(id)
		if art == null:
			continue
		var face := VillainFaces.box(id)
		var place := VillainFaces.place(id, art, BarGlass.FACE, BarGlass.FACE_ROOM)
		assert(place.position.y + face[2] * place.size.y >= -1.5 and place.position.y + face[3] * place.size.y <= BarGlass.PLATE.y + 1.0, id)
		assert(place.size.x * (face[1] - face[0]) <= BarGlass.FACE_ROOM.x + 0.1, id)


func _check_decks() -> void:
	var tray := hud.hero_decks
	await process_frame
	assert(tray.solid and tray._piles._piles.size() == g.heroes.size())
	var hero: HeroState = g.heroes[0]
	var high: float = tray._piles._piles[0].node.mesh.get_aabb().size.z
	assert(absf(high - DeckPiles.DEEP * hero.deck.size()) < 0.002, "%f for %d" % [high, hero.deck.size()])
	var kept := hero.deck.cards.duplicate()
	hero.deck.cards.resize(1)
	tray.queue_redraw()
	await process_frame
	assert(is_equal_approx(tray._piles._piles[0].node.mesh.get_aabb().size.z, DeckPiles.DEEP))
	hero.deck.cards.clear()
	tray.queue_redraw()
	await process_frame
	assert(not tray._piles._piles[0].picture.visible)
	hero.deck.cards.assign(kept)
	tray.queue_redraw()
	assert(tray.get_global_rect().encloses(tray.draw_origin(g.heroes.size() - 1)))


func _check_threat() -> void:
	for i in g.locations.size():
		if g.locations[i].has_active_threat():
			hud.hover_threat(i)
			hud.show_threat(i)
			await process_frame
			var card: ThreatCard = g.locations[i].threat
			assert(hud._threat_preview is ThreatGlass and hud._threat_preview.title.text == card.name and hud._threat_preview.visible)
			assert(hud._threat_preview._card.get_child_count() == (0 if card.henchman else card.covered().size()))
	hud.hide_location(-1)


func _check_off() -> void:
	WipSettings.set_enabled(WipSettings.GLASS_HUD, false)
	WipSettings.set_enabled(WipSettings.SOLID_DECKS, false)
	WipSettings.set_enabled(WipSettings.GLASS_WINDOWS, false)
	hud.refresh()
	await process_frame
	var bar := hud.story_bar
	assert(bar.glass == null and bar.cards.get_parent() == bar and bar.cards.position == Vector2(StorylineBar.FIRST_X, 7))
	assert(bar.portrait.self_modulate.a == 1.0 and bar._prev.texture_normal != null and bar.log_button.get_theme_stylebox("normal") is StyleBoxTexture)
	assert(not hud.log_view is LogGlass and not _end_button() is EndGlass and not hud.hero_decks.solid and hud._threat_preview is ThreatPreview)
	assert(hud.dock.position == ActionDock.PLACE)
	WipSettings.set_enabled(WipSettings.GLASS_HUD, true)
	WipSettings.set_enabled(WipSettings.SOLID_DECKS, true)
	hud.refresh()
	await process_frame
	assert(hud.story_bar.glass != null and _end_button() is EndGlass and hud.hero_decks.solid)
