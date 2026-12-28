extends Control
## The online lobby, on the holo table of the match (LobbyStage). At its entrance a player opens a
## lobby or types in the code of a friend (LobbyEntrance). Inside, everybody chooses a hero from the
## list at the foot (ActorTray), the host also the opponent, the rules (LobbyPlan) and bots, and
## starts the match once all are ready. Who is there comes from the OnlineSession, which goes on
## without this view.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Server := preload("res://scripts/tv/local_server.gd")
const Confirm := preload("res://scripts/view/menu/menu_confirm.gd")
const Challenges := preload("res://scripts/view/menu/challenge_screen.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const ALONE := ["127.0.0.1"]
const PAGE := preload("res://assets/gui/glass/page.png")
## Beside the code: how far it reaches (Rendezvous.Outlook).
const REACH := {
	Rendezvous.Outlook.ASKING: ["PRÜFE DAS INTERNET …", Kit.MUTED],
	Rendezvous.Outlook.GOOD: ["GILT AUCH ÜBERS INTERNET", LobbyKit.GREEN],
	Rendezvous.Outlook.HARD: ["ÜBERS INTERNET NICHT FÜR JEDEN", LobbyKit.GOLD],
	Rendezvous.Outlook.NONE: ["GILT GERADE NUR BEI DIR ZU HAUSE", LobbyKit.GOLD]}
## Whom the list is open for, besides the ids of places.
const NOBODY := 0
const FOE := -1

var stage := LobbyStage.new()
var entrance := LobbyEntrance.new()
var plan := LobbyPlan.new()
var tray := ActorTray.new()
var plates: Array[PlacePlate] = []
var go: LobbyButton
var _session: OnlineSession
## The hero selection (hero_selection.gd): data, favourites, pictures, the settings of a match.
var _selection: Node
var _shade := LobbyKit.Shade.new()
var _canvas: Control
var _rail := Control.new()
var _rail_glass: GlassPane
var _line: Label
var _reach: Label
var _keys := Control.new()
var _figures: Array[Button] = []
## The list is open for this place, or FOE.
var _open_for := NOBODY
## One's own choice is on its way to the host.
var _asked := false
## The hero to go back to when the list is closed without a choice.
var _before := ""
var _inside := false
var _starting := false
var _plan_in := 0.0


func setup(session: OnlineSession, selection: Node) -> void:
	name = "OnlineLobby"
	_session = session
	_selection = selection
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	add_child(stage)
	add_child(_shade)
	_canvas = Layout.make_canvas(self)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(entrance)
	entrance.create_wanted.connect(open_lobby)
	entrance.join_wanted.connect(join)
	entrance.cancel_wanted.connect(session.leave)
	_canvas.add_child(plan)
	plan.foe_wanted.connect(_open_tray.bind(FOE))
	plan.rules_wanted.connect(_open_rules)
	plan.places_wanted.connect(func() -> void: _selection._open_location_pool())
	for i in LobbyRoom.PLACES:
		_build_place(i)
	go = LobbyButton.new(_canvas, Rect2(620, 806, 360, 76), 34)
	go.name = "Go"
	go.pressed.connect(_on_go)
	_canvas.add_child(tray)
	tray.setup(selection)
	tray.looked.connect(_on_looked)
	tray.taken.connect(_on_taken)
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_rail)
	session.changed.connect(refresh)
	resized.connect(_fit)
	# An opponent of a campaign may still be chosen there.
	var foes: Dictionary = selection._db.villains
	if foes.get(selection._villain, {}).get("campaign_only", true):
		selection._villain = foes.keys().filter(func(id: String) -> bool: return not foes[id].get("campaign_only", false))[0]
	var mine := OnlineProfile.hero()
	if not _selection._db.heroes.has(mine):
		mine = _selection._db.scenario.get("heroes", ["iron_man"])[0]
	stage.show_place(LobbyStage.OWN, mine, _tint(mine), true, true)
	_inside = session.seated()
	stage.take_pose(LobbyStage.Pose.ROOM if _inside else LobbyStage.Pose.ENTRANCE, true)
	_enter()
	refresh()
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func _build_place(index: int) -> void:
	var figure := Button.new()
	figure.name = "Figure%d" % index
	figure.flat = true
	figure.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		figure.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	figure.pressed.connect(func() -> void: _open_tray(_place(index).id))
	_canvas.add_child(figure)
	_figures.append(figure)
	var plate := PlacePlate.new()
	plate.name = "Plate%d" % index
	plate.change_wanted.connect(func() -> void: _open_tray(_place(index).id))
	plate.bot_wanted.connect(_add_bot)
	plate.bot_unwanted.connect(func() -> void: _session.remove_bot(_place(index).id))
	_canvas.add_child(plate)
	plates.append(plate)


func _place(index: int) -> Dictionary:
	return _session.room.places[index] if index < _session.room.places.size() else {}


func _mine() -> Dictionary:
	return _session.room.of(_session.me)


func _hosts() -> bool:
	return _session.role == OnlineSession.Role.HOST


func _hero_name(id: String) -> String:
	return str(_selection._db.heroes.get(id, {}).get("name", ""))


func _tint(id: String) -> Color:
	return Color(str(_selection._db.heroes.get(id, {}).get("color", "#36c4ff")))


func _sound(key: String, offset := 0.0) -> void:
	var release := ReleaseSessionService.lookup(self)
	if release != null:
		release.sound(key, offset)


# ---------------------------------------------------------------- the picture

## The rail as wide as the window; everything else keeps its place in the middle.
func _fit() -> void:
	if _rail_glass == null:
		return
	var beside := maxf(0.0, (size.x - 1600.0) * 0.5)
	var above := maxf(0.0, (size.y - 900.0) * 0.5)
	_rail.position = Vector2(-beside, -above)
	_rail_glass.lay(Rect2(12, 4, 1576 + 2.0 * beside, 82))
	_keys.position.x = 2.0 * beside
	_rail.get_node("Code").position.x = beside
	_follow()


func _build_rail() -> void:
	for child in _rail.get_children():
		_rail.remove_child(child)
		if child != _keys:
			child.queue_free()
	for child in _keys.get_children():
		_keys.remove_child(child)
		child.queue_free()
	_rail_glass = LobbyKit.pane(_rail, Rect2(12, 4, 1576, 82), LobbyKit.SKY, {"corner": 18.0, "reach": 70.0})
	Kit.lettering(_rail, "LOBBY" if _inside else "ONLINE", Vector2(31, 9), 30)
	_line = Kit.lettering(_rail, "MIT FREUNDEN SPIELEN", Vector2(32, 47), 17, Kit.SOFT, 1)
	var middle := Control.new()
	middle.name = "Code"
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail.add_child(middle)
	if _inside:
		_show_code(middle)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail.add_child(_keys)
	var back := LobbyKit.key(_keys, "VERLASSEN" if _inside else "ZURÜCK", Rect2(1398, 26, 116, 38), 17)
	back.name = "Back"
	back.pressed.connect(_leave if _inside else close)
	var gear := LobbyKit.key(_keys, "", Rect2(1524, 26, 40, 38), 17, preload("res://assets/gui/glass/gear.png"))
	gear.name = "Settings"
	gear.pressed.connect(func() -> void: _selection._open_settings())
	if _inside and _hosts():
		var second := LobbyKit.key(_keys, "ZWEITES FENSTER", Rect2(1236, 26, 150, 38), 15)
		second.name = "SecondWindow"
		second.tooltip_text = "Zum Ausprobieren: öffnet das Spiel noch einmal. Das neue Fenster kommt von selbst in deine Lobby."
		second.pressed.connect(_open_second.bind(second))


func _show_code(middle: Control) -> void:
	var words := Kit.lettering(middle, _session.code, Vector2(568, 35), 33, Kit.PAPER, 2, 420.0)
	Kit.lettering(middle, "CODE", Vector2(569, 14), 17, LobbyKit.GOLD, 1)
	_reach = Kit.lettering(middle, "NUR WER IHN HAT, KOMMT HEREIN", Vector2(623, 16), 13, Kit.MUTED, 1)
	_reach.name = "Reach"
	var end := words.position.x + words.size.x + 24.0
	var copy := LobbyKit.key(middle, "KOPIEREN", Rect2(end, 25, 126, 40), 18, PAGE, LobbyKit.GOLD)
	copy.name = "Copy"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_session.code)
		copy.text = "KOPIERT")
	for x: float in [543.0, end + 150.0]:
		var split := Line2D.new()
		split.antialiased = true
		split.width = 1.4
		split.default_color = Color(0.55, 0.80, 1.0, 0.28)
		split.points = PackedVector2Array([Vector2(x + 8, 16), Vector2(x - 8, 73)])
		middle.add_child(split)


func _show_way_in() -> void:
	entrance.update(_session.role == OnlineSession.Role.GUEST, _session.problem, _session.progress())


## For the host: whether friends from other homes get in with this code.
func _show_reach() -> void:
	if not _inside or not Rendezvous.exists():
		return
	var words: Array = REACH[_session.outlook()]
	if _reach.text != words[0]:
		_reach.text = words[0]
		_reach.add_theme_color_override("font_color", words[1])
		_reach.reset_size()


## From the entrance into the lobby, or back.
func _enter() -> void:
	_build_rail()
	_open_for = NOBODY
	_asked = false
	tray.hide()
	entrance.visible = not _inside
	if not _inside:
		entrance.look_at_clipboard()
	_fit()


## Everything that depends on the session.
func refresh() -> void:
	if _starting:
		return
	if _inside != _session.seated():
		_inside = _session.seated()
		_enter()
		stage.take_pose(LobbyStage.Pose.ROOM if _inside else LobbyStage.Pose.ENTRANCE)
		if _inside:
			_settle()
	_show_way_in()
	if _inside:
		_refresh_room()
	_show_parts()


## Just come in: the place for a computer that is closed by mistake, and the first look at a hero.
func _settle() -> void:
	_sound("dock_open")
	if _hosts():
		LobbyEntrance.note_own(_session.code)
	elif not _session.own_pass().is_empty():
		OnlineProfile.remember_place(_session.code, _session.own_pass())
	if _mine().get("hero", "") == "":
		_open_tray.call_deferred(_session.me)


func _refresh_room() -> void:
	var room := _session.room
	_line.text = "PARTIE VON %s" % _session.name_of(OnlineSession.HOST).to_upper() if not _hosts() \
		else "ALLE PLÄTZE BESETZT" if room.places.size() == LobbyRoom.PLACES else "%d VON %d DABEI" % [room.places.size(), LobbyRoom.PLACES]
	_line.reset_size()
	var small := tray.visible
	for i in LobbyRoom.PLACES:
		var place := _place(i)
		var hero: String = place.get("hero", "")
		if not _selection._db.heroes.has(hero):
			hero = ""
		var mine: bool = place.get("id", 0) == _session.me
		stage.show_place(i, hero, _tint(hero), place.get("ready", false), mine)
		plates[i].show_place(place, _hero_name(hero), mine, _hosts(), small)
		_figures[i].disabled = not (mine or (_hosts() and place.get("bot", false)))
		_figures[i].mouse_default_cursor_shape = Control.CURSOR_ARROW if _figures[i].disabled else Control.CURSOR_POINTING_HAND
	_show_plan()
	_show_go()
	if _open_for == NOBODY:
		return
	tray.update(_owners(), room.places.size())
	if _asked and _mine().get("ready", false):
		_asked = false
		_sound("pawn_set")
		_close_tray()
	elif _open_for != FOE and room.of(_open_for).is_empty():
		_close_tray()


func _show_plan() -> void:
	var known: Dictionary = _selection._db.villains.get(_session.plan.get("villain", ""), {})
	if _open_for == FOE:
		known = _selection._db.villains.get(tray.current, known)
	plan.show_plan(_session.plan, known, _hosts(), _open_for == FOE)
	if not known.is_empty():
		stage.show_foe(known.id)


func _show_go() -> void:
	var others := _session.room.undecided()
	var ready: bool = _mine().get("ready", false)
	others.erase(_mine().get("name", ""))
	if _session.lost:
		go.say(LobbyButton.Look.OFF, "VERBINDE NEU …")
	elif not ready:
		go.say(LobbyButton.Look.GOLD, "HELD WÄHLEN")
	elif not _hosts():
		go.say(LobbyButton.Look.OFF, "WARTE AUF %s" % _session.name_of(OnlineSession.HOST).to_upper(), "DU BIST BEREIT")
	elif _session.room.people().size() < 2:
		go.say(LobbyButton.Look.OFF, "WARTE AUF FREUNDE", "SCHICK IHNEN DEN CODE")
	elif not others.is_empty():
		go.say(LobbyButton.Look.OPEN, "PARTIE STARTEN", "%s WÄHLT NOCH" % others[0].to_upper() if others.size() == 1 else "%s WÄHLEN NOCH" % " UND ".join(others).to_upper())
	else:
		go.say(LobbyButton.Look.GREEN, "PARTIE STARTEN", "ALLE SIND BEREIT")


## What can be seen: the places without the list, the list with small plates, the opponent above.
func _show_parts() -> void:
	var foe := _open_for == FOE
	plan.visible = _inside and (not tray.visible or foe)
	go.visible = _inside and not tray.visible
	for i in LobbyRoom.PLACES:
		plates[i].visible = _inside and not foe
		_figures[i].visible = _inside and not tray.visible
	_follow()


## The plates stand at the feet of the figures, also while the camera moves.
func _follow() -> void:
	var shift := -_canvas.position
	for i in LobbyRoom.PLACES:
		var foot := stage.foot(i) + shift
		plates[i].position = (foot + Vector2(-plates[i].size.x * 0.5, 2.0 if tray.visible else 6.0)).round()
		var frame := stage.frame(i)
		_figures[i].position = frame.position + shift
		_figures[i].size = frame.size
	entrance.plate.position = (stage.foot(LobbyStage.OWN) + shift + Vector2(-LobbyEntrance.NAME_PLATE.x * 0.5, 2.0)).round()


func _process(delta: float) -> void:
	if stage.moving():
		_follow()
	_plan_in -= delta
	if _plan_in > 0.0 or _starting:
		return
	_plan_in = 0.3
	if _hosts():
		# The settings are changed in windows of their own.
		_session.show_plan(LobbyPlan.of(_selection))
		_show_reach()
	elif not _inside and _session.role == OnlineSession.Role.GUEST:
		_show_way_in()


# ---------------------------------------------------------------- the list

func _owners() -> Dictionary:
	var owners := {}
	for place: Dictionary in _session.room.places:
		if place.ready and place.id != _open_for:
			owners[place.hero] = place.name
	return owners


## For one's own place, that of a bot, or the opponent (FOE).
func _open_tray(target: int) -> void:
	if not _inside or _starting or (target != FOE and _session.room.of(target).is_empty()):
		return
	_open_for = target
	_asked = false
	var team := _session.room.places.size()
	if target == FOE:
		tray.open("villain", "WÄHLE DEN GEGNER", _session.plan.get("villain", ""), {}, team)
	else:
		var place := _session.room.of(target)
		var hero: String = place.hero
		_before = hero if place.ready else ""
		if hero.is_empty():
			hero = _first_look()
		tray.open("hero", "HELD FÜR DEN BOT" if place.bot else "WÄHLE DEINEN HELDEN", hero, _owners(), team)
		if not place.bot:
			_session.pick(hero, false)
		stage.take_pose(LobbyStage.Pose.CHOICE)
	tray.modulate.a = 0.0
	tray.offset_transform_enabled = true
	tray.offset_transform_position = Vector2(0, 60)
	var way := tray.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	way.tween_property(tray, "modulate:a", 1.0, 0.25)
	way.tween_property(tray, "offset_transform_position", Vector2.ZERO, 0.35)
	refresh()


## The hero of the last time, or any other that is still free.
func _first_look() -> String:
	var mine := OnlineProfile.hero()
	var free := _free_heroes()
	return mine if mine in free else free.pick_random()


func _free_heroes() -> Array:
	return _selection._db.heroes.keys().filter(func(id: String) -> bool: return _session.room.taker(id).is_empty() and not _selection._hidden_heroes.has(id))


func _close_tray() -> void:
	var was := _open_for
	_open_for = NOBODY
	tray.hide()
	if was == _session.me and not _before.is_empty() and not _mine().get("ready", false):
		_session.pick(_before, true)
	stage.take_pose(LobbyStage.Pose.ROOM)
	refresh()


func _on_looked(id: String) -> void:
	if _open_for == _session.me:
		_session.pick(id, false)
	elif _open_for == FOE:
		_show_plan()


func _on_taken(id: String) -> void:
	if _open_for == FOE:
		_selection._villain = id
		_session.show_plan(LobbyPlan.of(_selection))
		_sound("plan_slam", -8.0)
		_close_tray()
	elif _open_for == _session.me:
		OnlineProfile.remember_hero(id)
		_asked = true
		_session.pick(id, true)
	elif _open_for != NOBODY:
		_session.pick(id, true, _open_for)
		_close_tray()


func _add_bot() -> void:
	_session.add_bot(_free_heroes().pick_random())
	_sound("pawn_set")


# ---------------------------------------------------------------- what the player does

func open_lobby() -> void:
	_session.open_lobby(entrance.player_name.text, addresses())


## With the pass of the last time, if it is the same lobby.
func join(text: String) -> void:
	var last := OnlineProfile.last_place()
	var same: bool = InviteCode.plain(last.code) == InviteCode.plain(text)
	_session.join(text, entrance.player_name.text, [], last["pass"] if same else PackedByteArray())


## Where friends reach this computer. Networks of virtual machines and the like only when there is
## nothing else, as every address makes the code longer.
static func addresses() -> Array:
	var all := Server.interfaces()
	var home := all.filter(func(address: String) -> bool: return not address.begins_with("172."))
	return home.slice(0, 3) if not home.is_empty() else all.slice(0, 2) if not all.is_empty() else ALONE


func _on_go() -> void:
	if not _mine().get("ready", false):
		_open_tray(_session.me)
	elif _hosts():
		_start()


## The heroes in the order of their places against the chosen opponent.
func _start() -> void:
	var db: ContentDB = _selection._db
	for alone: String in ["solo", CommanderMode.KIND, SuperVillain.KIND]:
		db.scenario.get("challenges", {}).erase(alone)
	db.scenario["training"] = false
	db.scenario["location_pool"] = LocationPool.enabled_ids(db, _selection._excluded_locations)
	db.scenario.villain = _selection._villain
	go.say(LobbyButton.Look.OFF, "LÄDT …")
	_starting = true
	_sound("turn_crash", -8.0)
	_selection.launch(_session.room.team())


func _open_rules() -> void:
	var db: ContentDB = _selection._db
	var screen := Challenges.new()
	add_child(screen)
	screen.setup(db.scenario.get("challenges", {}), func(values: Dictionary, _play: bool) -> void:
		db.scenario["challenges"] = values.duplicate(true)
		_plan_in = 0.0, true)


func _open_second(button: Button) -> void:
	button.disabled = true
	button.text = "WIRD GEÖFFNET …" if SecondWindow.open(_session.code, _session.room.people().size() + 1, get_window()) else "KLAPPT NICHT"
	var way := button.create_tween()
	way.tween_interval(4.0)
	way.tween_callback(func() -> void:
		button.disabled = false
		button.text = "ZWEITES FENSTER")


func _leave() -> void:
	if _hosts() and _session.room.people().size() > 1:
		Confirm.ask(self, "LOBBY SCHLIESSEN?", "Deine Freunde sind dann auch draußen. Der Code gilt danach nicht mehr.", "SCHLIESSEN", _session.leave)
	else:
		_session.leave()


## Back to the main menu.
func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) or _starting:
		return
	get_viewport().set_input_as_handled()
	if has_node("ChallengeScreen") or has_node("MenuConfirm"):
		return
	if tray.visible:
		_close_tray()
	elif _inside:
		_leave()
	else:
		close()
