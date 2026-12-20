extends RefCounted
## How the main menu, the campaigns and the hero selection hand over to each
## other. `s` is the hero selection (hero_selection.gd); its fields _mode and
## _team_return decide what WEITER and SPIELEN do.

const MainMenu := preload("res://scripts/view/menu/main_menu.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const SoloMode := preload("res://scripts/core/solo_mode.gd")


static func attach_menu(s: Node) -> Control:
	var menu := MainMenu.new()
	s.add_child(menu)
	menu.setup(s)
	return menu


static func menu_of(s: Node) -> Control:
	return s.get_node_or_null("MainMenu") as Control


## Back to the main menu from the selection.
static func show_menu(s: Node) -> void:
	for child in s.get_children():
		if child.name in ["GauntletMenu", "StatsScreen", "CampaignScreen"]:
			child.queue_free()
	s._team_return = Callable()
	var menu := menu_of(s)
	if menu != null:
		s.move_child(menu, -1)
		menu.present()


## mode: "play", "training" or "gauntlet" (WEITER returns the team to the campaign).
static func enter_mode(s: Node, mode: String, villain := "") -> void:
	s._mode = mode
	if villain.is_empty() and s._db.villains.get(s._villain, {}).get("mode") in ["score","survival","prelude"]:
		for id in s._db.villains:
			if not s._db.villains[id].get("campaign_only", false):
				villain = id
				break
	# S.H.I.E.L.D. solo (a challenge): one player, always three heroes.
	var solo := SoloMode.chosen(s._db.scenario)
	for n in s._sizes:
		s._sizes[n].disabled = solo and n != SoloMode.HEROES
	if solo:
		s._set_count(SoloMode.HEROES)
	if not villain.is_empty() and s._db.villains.has(villain):
		s._villain = villain
		s._preview_id = villain
	s._show_hero_page()
	_label_launch(s)
	s._refresh()


static func _label_launch(s: Node) -> void:
	var training: bool = s._mode == "training"
	var solo := SoloMode.chosen(s._db.scenario)
	s._play_title.text = "TRAINING" if training else "SOLO SPIELEN" if solo else "SPIELEN"
	s._training.visible = not training
	s._next.tooltip_text = s._db.villains[s._villain].name + " starten" if s._mode in ["score","prelude","survival"] else "Zurück zur Kampagne" if s._mode == "gauntlet" else "Zur Schurkenauswahl"


## WEITER in campaign mode: hand the team back to the Infinity Gauntlet screen.
static func return_team(s: Node) -> bool:
	if s._mode != "gauntlet" or not s._team_return.is_valid():
		return false
	var back: Callable = s._team_return
	s._team_return = Callable()
	s._mode = "play"
	_label_launch(s)
	back.call()
	return true


static func open_gauntlet(s: Node) -> void:
	var Campaign := preload("res://scripts/core/gauntlet.gd")
	var state: Dictionary = Campaign.load_point()
	if s._session and not s._session.next_gauntlet.is_empty():
		state = s._session.next_gauntlet.duplicate(true)
	if s._selected.is_empty() and not state.is_empty():
		var team: Array = state.team.filter(func(id: String) -> bool: return s._db.heroes.has(id))
		if s._sizes.has(team.size()):
			s._selected = team.duplicate()
			s._sizes[team.size()].button_pressed = true
			s._set_count(team.size())
	var screen: Control = preload("res://scripts/view/gauntlet_menu.gd").new()
	s.add_child(screen)
	var choose := func(ids: Array):
		s._launching = true
		await s.get_tree().process_frame
		await s.get_tree().process_frame
		s._start.call(ids)
	var pick_team := func():
		s._team_return = func():
			var menu := menu_of(s)
			if menu != null:
				menu.show()
				menu.modulate.a = 1.0
				s.move_child(menu, -1)
			open_gauntlet(s)
		enter_mode(s, "gauntlet")
		var menu := menu_of(s)
		if menu != null:
			menu.hide()
	screen.setup(s._db, state, s._selected if s._selected.size() == s._count else [],
		LocationPool.enabled_ids(s._db, s._excluded_locations), choose, pick_team)


static func resume(s: Node) -> void:
	if not s._gallery and not s._launching and s._session != null and s._session.has_save():
		s._launching = true
		s._session.resume_requested = true
		s._start.call([])
