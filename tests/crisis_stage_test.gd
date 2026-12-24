extends "res://tests/wip_scene.gd"
## WIP "Krisenmarker als Ereignis": the choice of a hero for a crisis token is a scene of its
## own with the name of the attack, answers at once and leaves nothing behind that catches
## clicks. Switched off, and for every other choice of a hero, the list asks as before.


func run() -> void:
	root.size = Vector2i(1600, 900)
	await _start()
	hud.banner.finish()
	await process_frame
	await _check_stage()
	_check_names()
	await _check_list()
	await _check_font()
	await _stop()
	print("CRISIS_STAGE_OK")
	quit()


func _ask(prompt := "Encephalo-Ray · Wer erhält einen Krisenmarker?", context := {"crisis": 1}) -> void:
	var options := g.heroes.map(func(h: HeroState) -> Dictionary: return {"label": h.name, "value": h})
	g.ask(prompt, options, g.add_crisis, null, "hero", context)
	hud._refresh_actions_and_hand()


func _check_stage() -> void:
	var stage := hud.crisis_stage
	assert(not stage.visible)
	for index in g.heroes.size():
		_ask()
		assert(stage.open and stage.visible and not hud._decision.visible)
		assert(stage._stage.get_node("Attack").text == "ENCEPHALO-RAY")
		assert(stage._stage.get_node("Question").text == "Wer erhält einen Krisenmarker?")
		assert(stage._heroes.size() == g.heroes.size())
		# A refresh in between keeps the scene as it is.
		var button: Button = stage._heroes[index]
		hud._refresh_actions_and_hand()
		assert(is_same(button, stage._heroes[index]))
		await create_timer(0.6).timeout
		var hero: HeroState = g.heroes[index]
		var before := int(g.crisis_tokens.get(hero, 0))
		_click(button.get_global_rect().get_center())
		assert(g.pending.is_empty() and int(g.crisis_tokens.get(hero, 0)) == before + 1)
		# Only a picture from here on.
		assert(not stage.open and stage._dim.mouse_filter == Control.MOUSE_FILTER_IGNORE)
		assert(stage._heroes.all(func(b: Button) -> bool: return b.mouse_filter == Control.MOUSE_FILTER_IGNORE))
		await create_timer(1.0).timeout
		assert(not stage.visible)
	# The next question may come while the last one still leaves.
	_ask()
	stage._choose(0)
	_ask()
	assert(stage.open and stage.visible)
	await create_timer(1.0).timeout
	assert(stage.open and stage.visible and is_equal_approx(stage.modulate.a, 1.0))
	stage._choose(1)
	await create_timer(1.0).timeout
	assert(not stage.visible)


## The rules say for each such question that it is about a crisis token.
func _check_names() -> void:
	var options := g.heroes.duplicate()
	preload("res://scripts/core/expansion_villain_effects.gd").choose(g, options, 1, true)
	assert(g.pending.crisis == 1)
	hud._refresh_actions_and_hand()
	assert(hud.crisis_stage._stage.get_node("Question").text == "Wer erhält eine Krise?")
	assert(not str(hud.crisis_stage._stage.get_node("Attack").text).is_empty())
	g.resolve_choice(0)
	preload("res://scripts/core/expansion_villain_effects.gd").choose(g, options, 1)
	assert(not g.pending.has("crisis"))
	hud._refresh_actions_and_hand()
	assert(not hud.crisis_stage.open and hud.choice_stage.open and not hud._decision.visible)
	g.resolve_choice(0)
	hud._refresh_actions_and_hand()
	assert(not hud.choice_stage.open)


## Without this stage it is a question like any other about heroes: portraits, or the list.
func _check_list() -> void:
	WipSettings.set_enabled(WipSettings.CRISIS_STAGE, false)
	_ask()
	assert(not hud.crisis_stage.open and hud.choice_stage.open and not hud._decision.visible)
	WipSettings.set_enabled(WipSettings.HERO_PICK, false)
	hud._refresh_actions_and_hand()
	assert(not hud.choice_stage.open and hud._decision.visible and hud._actions_box.get_child_count() == g.heroes.size())
	WipSettings.set_enabled(WipSettings.HERO_PICK, true)
	WipSettings.set_enabled(WipSettings.CRISIS_STAGE, true)
	hud._refresh_actions_and_hand()
	assert(hud.crisis_stage.open and not hud.choice_stage.open and not hud._decision.visible)
	hud.crisis_stage._choose(0)
	await create_timer(1.0).timeout


## The font file tears some pairs apart; no font of the game does that any more.
func _check_font() -> void:
	for font: Font in [TableStyle.body_font, TableStyle.display_font, TableStyle.name_font, HudSkin.heading, HudSkin.italic]:
		for pair: String in ["Wä", "aß", "eß", "iß", "nä", "gü", "tü", "rö", "e’"]:
			var width := font.get_string_size(pair, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			var apart := font.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + font.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			assert(absf(width - apart) < 3.0, pair)
	# Signs it only has as an empty box come from another font, all others still from itself.
	var server := TextServerManager.get_primary_interface()
	for font: Font in [TableStyle.body_font, HudSkin.heading, HudSkin.italic]:
		var files := font.get_rids()
		for one: String in TableStyle.BOXES:
			assert(not server.font_has_char(files[0], one.unicode_at(0)) and server.font_has_char(files[1], one.unicode_at(0)), one)
		for one: String in "AZaz09ÄÖÜäöüßé·–—„“’…%+&!?":
			assert(server.font_has_char(files[0], one.unicode_at(0)), one)
	await process_frame
