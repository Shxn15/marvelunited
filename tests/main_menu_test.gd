extends SceneTree
## Main menu, campaigns and the Infinity Gauntlet team choice round trip.


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.next_gauntlet = {}
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames()
	var s = scene._selection
	var menu: Control = s.get_node("MainMenu")
	assert(menu.visible and menu.get_index() == s.get_child_count() - 1)
	# Draft settings stay local until the user applies them.
	var launch := menu.find_child("Challenges",true,false) as Button
	launch.pressed.emit()
	var screen = menu.get_node("ChallengeScreen")
	screen._toggle("hard")
	screen._toggle("secret_identity")
	assert(not s._db.scenario.has("challenges"))
	screen._apply(false)
	await _frames()
	assert(s._db.scenario.challenges == {"difficulty":"hard","secret_identity":true})
	launch.pressed.emit()
	screen = menu.get_node("ChallengeScreen")
	screen._toggle("plan_b")
	screen.queue_free()
	await _frames()
	assert(not s._db.scenario.challenges.has("plan_b"))
	# SPIELEN: normal selection.
	menu._play()
	await create_timer(0.4).timeout
	assert(not menu.visible and s._mode == "play" and s._hero_page.visible and s._play_title.text == "SPIELEN")
	s.show_menu()
	assert(menu.visible)
	# TRAININGSRAUM: the launch button starts a training match.
	menu._training()
	await create_timer(0.4).timeout
	assert(s._mode == "training" and s._play_title.text == "TRAINING" and not s._training.visible)
	s.show_menu()
	# Sinister Six from the campaigns preselects the villain.
	menu._campaigns()
	var campaigns: Control = menu.get_node("CampaignScreen")
	campaigns.open_tab(1)
	campaigns.open_tab(0)
	menu.play_sinister_six()
	await create_timer(0.4).timeout
	assert(s._villain == "sinister_six" and s._mode == "play")
	s.show_menu()
	await _frames()
	assert(not menu.has_node("CampaignScreen") or menu.get_node("CampaignScreen").is_queued_for_deletion())
	# Infinity Gauntlet: no team yet -> choose one in the selection -> back to the campaign.
	s._selected = []
	s._set_count(2)
	s._open_gauntlet()
	var gauntlet: Control = s.get_node("GauntletMenu")
	assert(gauntlet.begin.disabled and gauntlet.team.is_empty())
	gauntlet._choose_team.call()
	gauntlet.queue_free()
	await _frames()
	assert(s._mode == "gauntlet" and not menu.visible and s._hero_page.visible)
	s._selected = ["iron_man", "black_widow"]
	s._show_foe_page()
	await _frames()
	assert(s._mode == "play" and not s._choosing_foe)
	var back: Control = s.get_node("GauntletMenu")
	assert(back != gauntlet and back.team == ["iron_man", "black_widow"] and not back.begin.disabled)
	back._select(back.candidates[1])
	assert(back.choice == back.candidates[1])
	back.queue_free()
	await _frames()
	scene.queue_free()
	await _frames()
	print("MAIN_MENU_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
