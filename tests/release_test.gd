extends SceneTree

func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	db.scenario["heroes"] = ["captain_america", "hulk"]
	db.scenario["villain"] = "ultron"
	db.scenario["training"] = true
	var g := GameController.new()
	g.setup(db, 42)
	assert(g.training_mode() and g.storyline.is_empty())
	assert(g.phase == GameController.Phase.HERO_PLAY and not g.is_busy())
	var original := g.villain.deck.size()
	g.training_command({"kind":"move_hero", "hero":0, "location":1})
	g.training_command({"kind":"clear_threat", "location":1})
	g.training_command({"kind":"wild", "hero":0})
	g.training_command({"kind":"card", "hero":0, "card":0})
	assert(g.active_hero().location == 1 and g.active_hero().tokens[Sym.WILD] == 1)
	assert(g.phase == GameController.Phase.HERO_ACTIONS)
	assert(not g.locations[1].has_active_threat())
	assert(g.storyline.size() == 1)
	g.villain_interval = 1
	g.perform({"kind":"end_turn", "use_location":false})
	assert(g.villain.deck.size() == original)
	# Replay all commands and real actions against the same seed.
	var restored := GameController.new()
	restored.setup(db, 42)
	restored.villain_interval = 1
	for entry in g.journal:
		if entry.has("training"):
			restored.training_command(entry.training)
		elif entry.has("action"):
			restored.perform(entry.action)
		elif entry.has("choice"):
			restored.resolve_choice(int(entry.choice))
	assert(restored.log_lines == g.log_lines)
	assert(restored.rng.state == g.rng.state)
	assert(restored.active_hero().id == g.active_hero().id)
	assert(restored.storyline.size() == g.storyline.size())
	for i in g.heroes.size():
		assert(restored.heroes[i].location == g.heroes[i].location)
		assert(restored.heroes[i].deck.size() == g.heroes[i].deck.size())
		assert(restored.heroes[i].hand.size() == g.heroes[i].hand.size())
		assert(restored.heroes[i].tokens == g.heroes[i].tokens)
	assert(MatchHistory.summary([{"won":true},{"won":false}]) == "2 Partien · 1 Siege · 1 Niederlagen · 50 % Siegquote")
	assert(g.rescued_total == restored.rescued_total and g.defeated_total == restored.defeated_total)
	var before := g.defeated_total
	g._record_defeat_thug(0,0)
	assert(g.defeated_total == before+1)
	var rescues := g.rescued_total
	g._record_rescue_civilian(0,0)
	assert(g.rescued_total == rescues+1)
	g.abandon()
	restored.abandon()
	assert(ResourceLoader.exists("res://assets/fonts/AgencyFB-Bold.ttf"))
	assert(TableStyle._agency != null)
	assert(TableStyle.display_font == TableStyle._agency and TableStyle.body_font == TableStyle._agency and TableStyle.name_font == TableStyle._agency)
	var session := ReleaseSessionService.new()
	session._load_punches()
	session._load_action_sounds()
	assert(ResourceLoader.exists("res://assets/gui/brand_logo.png"))
	assert(session._sounds.has("rescue") and session._sounds.has("turn"))
	for key in ["rescue","turn"]:
		assert(session._sounds[key] is AudioStreamMP3 and session._sounds[key].get_length() > 0.0)
	for key: String in ReleaseSessionService.FILES:
		assert(session._sounds.has(key) and session._sounds[key].get_length() > 0.0)
	# A thrown card is heard where it lands; every other card keeps its short tone.
	WipSettings.use_defaults()
	var hero_line := "  Hulk spielt \"Smash\" (Angriff)."
	var villain_line := "[b]Schurkenzug:[/b] Ultron spielt \"Encephalo-Ray\"."
	assert(session._thrown(hero_line) and session._thrown(villain_line))
	assert(not session._thrown("  Ultron spielt einen zusätzlichen Masterplan."))
	WipSettings.set_enabled(WipSettings.STORY_PLAY,false)
	assert(not session._thrown(hero_line) and session._thrown(villain_line))
	WipSettings.set_enabled(WipSettings.PLAN_SLAM,false)
	assert(not session._thrown(villain_line))
	WipSettings.use_defaults()
	# Long texts wrap, in the glass of the HUD a little narrower than in the old frame.
	for glass: bool in [false, true]:
		WipSettings.set_enabled(WipSettings.GLASS_HUD, glass)
		var preview := TableStyle.readable_tooltip("Eine längere deutsche Kartenbeschreibung muss korrekt umgebrochen werden.")
		var preview_label := preview.get_child(0) as Label
		assert(preview_label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART)
		assert(preview_label.custom_minimum_size.x == (320 if glass else 354))
		preview.free()
	assert(session._punches.size() == 3)
	for clip in session._punches:
		assert(clip is AudioStreamMP3 and clip.get_length() > 0.0)
	for i in 12:
		var previous := session._last_punch
		session.punch()
		assert(session._last_punch >= 0 and session._last_punch != previous)
	session.free()
	for location in db.locations.values():
		assert(ResourceLoader.exists(str(location.texture)))
	print("RELEASE_TEST_OK")
	quit()
