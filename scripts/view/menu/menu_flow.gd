extends RefCounted
## How the main menu, the campaigns and the hero selection hand over to each
## other. `s` is the hero selection (hero_selection.gd); its fields _mode and
## _team_return decide what its golden button does.

const MainMenu := preload("res://scripts/view/menu/main_menu.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const SoloMode := preload("res://scripts/core/solo_mode.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const DIRECT := ["score", "prelude", "survival", "days_of_future_past"]
const CAMPAIGNS := ["gauntlet", "phoenix"]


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
		if child.name in ["GauntletMenu", "PhoenixMenu", "StatsScreen", "CampaignScreen"]:
			child.queue_free()
	s._team_return = Callable()
	var menu := menu_of(s)
	if menu != null:
		s.move_child(menu, -1)
		s.screen.hide()
		menu.present()


## mode: "play", "training" or a campaign, "gauntlet" and "phoenix" (WEITER returns the
## team to it).
static func enter_mode(s: Node, mode: String, villain := "") -> void:
	s._mode = mode
	if mode != "phoenix":
		s.set_banned([])
	if villain.is_empty() and s._db.villains.get(s._villain, {}).get("mode") in DIRECT:
		for id in s._db.villains:
			if not s._db.villains[id].get("campaign_only", false):
				villain = id
				break
	# S.H.I.E.L.D. solo (a challenge): one player, always three heroes.
	if SoloMode.chosen(s._db.scenario):
		s._set_count(SoloMode.HEROES)
	if not villain.is_empty() and s._db.villains.has(villain):
		s._villain = villain
	s._choosing_foe = false
	s.screen.enter()
	s._refresh()


## The golden button in campaign mode: hand the team back to the campaign screen.
static func return_team(s: Node) -> bool:
	if s._mode not in CAMPAIGNS or not s._team_return.is_valid():
		return false
	var back: Callable = s._team_return
	s._team_return = Callable()
	s._mode = "play"
	back.call()
	return true


## Whom a campaign leads to: its last opponent, or the first who still stands under the name of all.
static func campaign_foe(db: ContentDB, mode: String) -> Dictionary:
	if mode == "gauntlet":
		return db.villains[Campaign.FINAL_OPPONENT]
	var left := PhoenixCampaign.candidates(db, PhoenixCampaign.load_point())
	return {"id": (left if not left.is_empty() else PhoenixCampaign.villains(db))[0], "name": "Phoenix Five"}


static func open_gauntlet(s: Node) -> void:
	var state: Dictionary = Campaign.load_point()
	if s._session and not s._session.next_gauntlet.is_empty():
		state = s._session.next_gauntlet.duplicate(true)
	_offer_team(s, state)
	var screen: Control = preload("res://scripts/view/gauntlet_menu.gd").new()
	s.add_child(screen)
	screen.setup(s._db, state, s._selected if s._selected.size() == s._count else [],
		LocationPool.enabled_ids(s._db, s._excluded_locations), launch.bind(s),
		_pick_team.bind(s, "gauntlet", open_gauntlet))


static func open_phoenix(s: Node) -> void:
	var state := PhoenixCampaign.load_point()
	if s._session and not s._session.next_phoenix.is_empty():
		state = s._session.next_phoenix.duplicate(true)
	_offer_team(s, state)
	var screen: Control = preload("res://scripts/view/phoenix/phoenix_menu.gd").new()
	s.add_child(screen)
	screen.setup(s._db, state, s._selected if s._selected.size() == s._count else [],
		LocationPool.enabled_ids(s._db, s._excluded_locations), launch.bind(s),
		_pick_phoenix_team.bind(s))


## Only heroes the campaign allows by now, whatever progress the screen shows.
static func _pick_phoenix_team(blocked: Array, s: Node) -> void:
	_pick_team(s, "phoenix", open_phoenix)
	s.set_banned(blocked)


## The team of the last battle, unless one is chosen already.
static func _offer_team(s: Node, state: Dictionary) -> void:
	if not s._selected.is_empty() or state.is_empty():
		return
	var team: Array = state.team.filter(func(id: String) -> bool: return s._db.heroes.has(id))
	if team.size() in [2, 3, 4]:
		s._selected = team.duplicate()
		s._set_count(team.size())


## The match begins with these heroes, once this frame has been drawn.
static func launch(ids: Array, s: Node) -> void:
	s._launching = true
	await s.get_tree().process_frame
	await s.get_tree().process_frame
	s._start.call(ids)


## The hero selection for a campaign; WEITER opens its screen again.
static func _pick_team(s: Node, mode: String, open: Callable) -> void:
	s._team_return = func():
		var menu := menu_of(s)
		if menu != null:
			s.screen.hide()
			s.move_child(menu, -1)
			menu.present()
			menu.modulate.a = 1.0
		open.call(s)
	enter_mode(s, mode)
	var menu := menu_of(s)
	if menu != null:
		menu.hide()


static func resume(s: Node) -> void:
	if not s._gallery and not s._launching and s._session != null and s._session.has_save():
		s._launching = true
		s._session.resume_requested = true
		s._start.call([])
