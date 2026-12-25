extends Control
## Main menu: the first screen. The hero played last stands on the holo table, the opponent of the
## day in the sky behind the city (MenuStage); the entries on the left change what is shown there.
## SPIELEN leads to the selection of heroes and opponent, WEITERSPIELEN back into the saved match,
## KAMPAGNE to the campaigns, TRAINING to the selection in training mode. It lies over the selection
## (hero_selection.gd), which stays loaded underneath, so the phone remote keeps working.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const CampaignScreen := preload("res://scripts/view/menu/campaign_screen.gd")
const Challenges := preload("res://scripts/view/menu/challenge_screen.gd")
const LEFT := 56.0
const WIDE := 456.0
## The right edge of what is said about the opponent.
const RIGHT := 1546.0
const HERO_AT := Vector3(0.520, 0.80, 0.858)
## With friends: one's own place, and theirs behind it.
const OWN_AT := Vector3(0.465, 0.68, 0.850)
const FRIENDS := [Vector3(0.655, 0.46, 0.705), Vector3(0.797, 0.43, 0.680), Vector3(0.930, 0.40, 0.660)]
## The stage follows the pointer once it has rested on an entry for so long.
const REST := 0.14
static var studio_profile := preload("res://design/studio.tres")

## The hero selection underneath (hero_selection.gd).
var selection: Node
var stage: MenuStage
var _canvas: Control
var _shade := StageShade.new(0.60, 0.80, 0.30, 0.66)
var _entries: Array[Control] = []
## The large entries by name, what each shows on the stage, and the one that is picked.
var _large: Array[MenuEntry] = []
var _scenes := {}
var _picked: MenuEntry
var _about: Control
var _shown := ""
var _rest := 0.0
var _rows: Array = []
var _save := {}


func setup(p_selection: Node) -> void:
	selection = p_selection
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	stage = MenuStage.new()
	stage.pictures.small = func(id: String) -> Texture2D: return selection._previews.texture("actor", id)
	stage.busy_path = func(path: String) -> bool: return selection._previews.has_pending(path)
	stage.covered = _covered
	add_child(stage)
	add_child(_shade)
	_canvas = Layout.make_canvas(self)
	_rows = MatchStats.normalize(MatchHistory.load_history())
	var session := ReleaseSessionService.lookup(selection)
	if session != null and session.has_save():
		_save = session.load_save()
	_build()
	present()


## Whether a screen of its own fills the window.
func _covered() -> bool:
	for path: String in ["CampaignScreen", "ChallengeScreen", "OnlineLobby", "RulesScreen", "../StatsScreen", "../GalleryScreen", "../GauntletMenu", "../PhoenixMenu"]:
		var screen := get_node_or_null(path) as Control
		if screen != null and screen.visible and screen.modulate.a > 0.99:
			return true
	return false


# ---------------------------------------------------------------- the entries

func _build() -> void:
	var logo := preload("res://scripts/view/brand.gd").new()
	Layout.place(_canvas, logo, Rect2(48, 26, 300, 182))
	_entries.append(logo)
	_entries.append(Kit.lettering(_canvas, "STORYLINE HEROES", Vector2(60, 212), 23, Kit.GOLD, 2))
	var campaign := _campaign_line()
	if not _save.is_empty():
		_entry("Resume", Rect2(LEFT, 270, WIDE, 116), "WEITERSPIELEN", "GEGEN " + _name_of(_save.scenario.get("villain", "")), 53, _resume)
		_key("Play", "NEUE PARTIE", Rect2(LEFT, 402, WIDE, 46), _play)
		_entry("Campaigns", Rect2(LEFT, 464, WIDE, 84), "KAMPAGNE", campaign, 46, _campaigns)
		_entry("Online", Rect2(LEFT, 564, WIDE, 84), "ONLINE", "MIT FREUNDEN, JEDER AN SEINEM PC", 46, open_online)
	else:
		_entry("Play", Rect2(LEFT, 270, WIDE, 116), "SPIELEN", "TEAM UND GEGNER WÄHLEN", 68, _play)
		_entry("Campaigns", Rect2(LEFT, 404, WIDE, 92), "KAMPAGNE", campaign, 50, _campaigns)
		_entry("Online", Rect2(LEFT, 512, WIDE, 92), "ONLINE", "MIT FREUNDEN, JEDER AN SEINEM PC", 50, open_online)
	var y := 664.0 if not _save.is_empty() else 624.0
	_key("Training", "TRAINING", Rect2(LEFT, y, WIDE * 0.5 - 6, 46), _training)
	_key("Tutorial", "TUTORIAL", Rect2(LEFT + WIDE * 0.5 + 6, y, WIDE * 0.5 - 6, 46), start_tutorial)
	_badge()
	_rail()
	_scenes = {"Resume": _show_save, "Play": _show_daily, "Campaigns": _show_campaign, "Online": _show_friends}
	_pick(_large[0], true)


func _entry(id: String, rect: Rect2, title: String, line: String, fs: int, action: Callable) -> void:
	var entry := MenuEntry.new(rect, title, line, fs)
	entry.name = id
	_canvas.add_child(entry)
	entry.pressed.connect(action)
	entry.mouse_entered.connect(_pick.bind(entry))
	entry.focus_entered.connect(_pick.bind(entry))
	_entries.append(entry)
	_large.append(entry)


func _key(id: String, words: String, rect: Rect2, action: Callable, hot := Color.TRANSPARENT) -> Button:
	var key := LobbyKit.key(_canvas, words, rect, 20, null, hot)
	key.name = id
	key.pressed.connect(action)
	_entries.append(key)
	return key


## The golden one. The stage follows when the pointer stays.
func _pick(entry: MenuEntry, at_once := false) -> void:
	if entry == _picked:
		return
	_picked = entry
	_rest = 0.0
	for other in _large:
		other.pick(other == entry, at_once)


## The rail at the foot: everything beside the game.
func _rail() -> void:
	var glass := LobbyKit.pane(_canvas, Rect2(12, 836, 1576, 52), LobbyKit.SKY, {"corner": 16.0, "reach": 70.0, "solid": 0.88})
	_entries.append(glass)
	var x := 44.0
	var words := [["Gallery", "GALERIE", _gallery], ["Stats", "STATISTIKEN", _stats], ["Rules", "REGELN", open_rules],
		["Challenges", "HERAUSFORDERUNGEN", open_challenges], ["Tv", "TV-MODUS", _tv], ["Options", "EINSTELLUNGEN", _options]]
	for i in words.size():
		if i > 0:
			_split(x + 6.0)
			x += 12.0
		x += _word(words[i][0], words[i][1], x, words[i][2]).size.x
	var quit := _word("Quit", "BEENDEN", 0.0, func() -> void: get_tree().quit(), Kit.MUTED)
	quit.position.x = 1558.0 - quit.size.x
	_canvas.move_child(quit, -1)


func _word(id: String, words: String, x: float, action: Callable, color := Kit.PAPER) -> Button:
	var word := Button.new()
	word.name = id
	word.text = words
	word.flat = true
	word.focus_mode = Control.FOCUS_NONE
	word.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		word.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var font := Kit.Art._type(1)
	word.add_theme_font_override("font", font)
	word.add_theme_font_size_override("font_size", 20)
	for state: Array in [["font_color", color], ["font_hover_color", Kit.GOLD], ["font_pressed_color", Color.WHITE], ["font_hover_pressed_color", Color.WHITE]]:
		word.add_theme_color_override(state[0], state[1])
	_canvas.add_child(word)
	word.size = Vector2(ceilf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 28.0, 44.0)
	word.position = Vector2(x, 840.0)
	word.pressed.connect(action)
	_entries.append(word)
	return word


func _split(x: float) -> void:
	var line := Line2D.new()
	line.antialiased = true
	line.width = 1.4
	line.default_color = Color(0.55, 0.80, 1.0, 0.28)
	line.points = PackedVector2Array([Vector2(x + 3.6, 849), Vector2(x - 3.6, 875)])
	_canvas.add_child(line)


## Level and rank; a click opens the statistics.
func _badge() -> void:
	var rank := MatchStats.rank(_rows)
	var button := Button.new()
	button.name = "Rank"
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Statistiken öffnen"
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	Layout.place(_canvas, button, Rect2(1274, 24, 302, 78))
	var glass := LobbyKit.pane(button, Rect2(0, 0, 302, 78), Kit.GOLD, {"corner": 16.0, "reach": 40.0, "solid": 0.62})
	glass.show_behind_parent = true
	LobbyKit.centered(button, str(int(rank.level)), 43.0, 8.0, 46, Kit.GOLD)
	Kit.lettering(button, str(rank.name).to_upper(), Vector2(106, 8), 25, Kit.PAPER, 0, 186.0)
	var share := clampf(float(rank.into) / maxf(1.0, float(rank.needed)), 0.0, 1.0)
	for part: Array in [[104.0, Color(0.55, 0.72, 0.88, 0.22)], [104.0 * share, Kit.GOLD]]:
		var bar := Polygon2D.new()
		bar.polygon = PackedVector2Array([Vector2(106, 50), Vector2(106.0 + part[0], 50), Vector2(103.0 + part[0], 59), Vector2(103, 59)])
		bar.color = part[1]
		bar.antialiased = true
		button.add_child(bar)
	var count := Kit.lettering(button, "%d / %d" % [int(rank.into), int(rank.needed)], Vector2(0, 44), 14, Kit.SOFT, 1)
	count.position.x = 282.0 - count.size.x
	button.pressed.connect(_stats)
	button.mouse_entered.connect(func() -> void: button.modulate = Color(1.18, 1.14, 1.06))
	button.mouse_exited.connect(func() -> void: button.modulate = Color.WHITE)
	_entries.append(button)


# ---------------------------------------------------------------- the stage behind

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _picked == null or _shown == str(_picked.name):
		return
	_rest += delta
	if _rest >= REST or _shown.is_empty():
		_show_scene(str(_picked.name))


func _show_scene(id: String) -> void:
	_shown = id
	_scenes[id].call()


## Who stands on the table: the first in front, the others only with friends.
func _heroes(ids: Array, together := false) -> void:
	for i in MenuStage.PLACES:
		var id: String = ids[i] if i < ids.size() and (i == 0 or together) else ""
		var figure := stage.figures[i]
		figure.look(1.0, false)
		if not id.is_empty():
			figure.stand((OWN_AT if i == 0 else FRIENDS[i - 1]) if together else HERO_AT)
		stage.show_figure(i, id, StageFigure.Kind.NONE if id.is_empty() else StageFigure.Kind.THERE)


## The hero played last, or the first of the usual team.
func _last_team() -> Array:
	var team: Array = _rows.back().heroes if not _rows.is_empty() else []
	team = team.filter(func(id: String) -> bool: return selection._db.heroes.has(id))
	return team if not team.is_empty() else selection._db.scenario.get("heroes", []).filter(func(id: String) -> bool: return selection._db.heroes.has(id))


func _name_of(villain: String) -> String:
	return str(selection._db.villains.get(villain, {}).get("name", "UNBEKANNT")).to_upper()


## What stands below the opponent; `todo` is a button.
func _tell(over: String, title: String, line: String, hot: Color, todo := "", action := Callable()) -> void:
	if _about != null:
		_about.queue_free()
	_about = Control.new()
	_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_about)
	var above := Kit.lettering(_about, over, Vector2(0, 612), 20, hot.lightened(0.12), 3)
	Kit.shade(above)
	above.position.x = RIGHT - above.size.x
	var name_of := Kit.lettering(_about, title, Vector2(0, 632), 76, Kit.PAPER, 0, 560.0)
	Kit.shade(name_of)
	name_of.position.x = RIGHT + 2.0 - name_of.size.x
	var text := Kit.body(_about, line, 520.0, 17, Color("#ffd9d6") if hot == LobbyKit.CORAL else Color("#d3ecff"))
	text.text = "[right]" + text.text + "[/right]"
	text.position = Vector2(RIGHT - 520.0, 728.0)
	text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	text.add_theme_constant_override("shadow_offset_y", 2)
	text.add_theme_constant_override("shadow_outline_size", 5)
	if not todo.is_empty():
		var go := LobbyKit.key(_about, todo, Rect2(RIGHT - 206.0, 764, 206, 48), 20, null, hot)
		go.name = "Go"
		go.pressed.connect(action)
	_about.modulate.a = 0.0
	_about.create_tween().tween_property(_about, "modulate:a", 1.0, 0.28).set_delay(0.10)


func _show_daily() -> void:
	var id := _daily()
	_heroes(_last_team())
	stage.show_foe(id)
	stage.take(&"menu")
	if id.is_empty():
		return
	_tell("GEGNER DES TAGES", _name_of(id), _record_against(id), LobbyKit.CORAL, "HERAUSFORDERN", func() -> void:
		selection.enter_mode("play", id)
		leave())


func _show_save() -> void:
	var scenario: Dictionary = _save.scenario
	var villain := str(scenario.get("villain", ""))
	_heroes(scenario.get("heroes", []).filter(func(id: String) -> bool: return selection._db.heroes.has(id)))
	stage.show_foe(villain if selection._db.villains.has(villain) else "")
	stage.take(&"menu")
	var left := _life_left(_save)
	_tell("DEINE LETZTE PARTIE", _name_of(villain), "Noch %d Leben, dann habt ihr es geschafft." % left if left > 1 else "Euer Team wartet schon.", LobbyKit.CORAL)


## Lives of the opponent in a save; -1 where it does not say.
static func _life_left(save: Dictionary) -> int:
	for entry: Dictionary in save.get("state", {}).get("objects", []):
		if str(entry.get("script", "")).ends_with("/villain_state.gd"):
			return int(entry.get("fields", {}).get("health", -1))
	return -1


func _show_campaign() -> void:
	var state := Campaign.load_point()
	_heroes(_last_team())
	stage.show_foe(Campaign.FINAL_OPPONENT, _stones())
	stage.take(&"menu")
	if state.is_empty():
		_tell("INFINITY GAUNTLET", _name_of(Campaign.FINAL_OPPONENT), "Vier Kämpfe, sechs Infinity-Steine und am Ende er.", LobbyKit.CORAL, "ZUR KAMPAGNE", _campaigns)
	else:
		_tell("INFINITY GAUNTLET", _name_of(Campaign.FINAL_OPPONENT), "Er hat schon %d von 6 Steinen." % state.stones.size(), LobbyKit.CORAL, "WEITERKÄMPFEN", open_gauntlet)


## Where the stones are on his picture (data/gauntlet.json); they keep their light.
static func _stones() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/gauntlet.json"))
	return (data.get("glove", []) as Array).map(func(stone: Array) -> Array: return [stone[0], stone[1], stone[2], Color(str(stone[3]))])


func _campaign_line() -> String:
	var state := Campaign.load_point()
	if state.is_empty():
		return "INFINITY GAUNTLET, PHOENIX FIVE UND MEHR"
	var battle: int = state.opponents.size() + 1
	return "INFINITY GAUNTLET  ·  " + ("KAMPF %d VON 4" % battle if battle < 4 else "DAS FINALE")


func _show_friends() -> void:
	var team := _last_team()
	for id: String in selection._db.heroes:
		if team.size() < MenuStage.PLACES and id not in team:
			team.append(id)
	_heroes(team, true)
	stage.take(&"friends")
	_tell("2 BIS 4 SPIELER", "MIT FREUNDEN", "Einer öffnet die Lobby, die anderen geben den Code ein.", LobbyKit.SKY)


## A villain that changes every day.
func _daily() -> String:
	var villains: Dictionary = selection._db.villains
	var ids: Array = villains.keys().filter(func(id: String) -> bool:
		return not villains[id].get("campaign_only", false) and not villains[id].has("mode") and id != Campaign.FINAL_OPPONENT)
	ids.sort()
	var today := Time.get_date_dict_from_system()
	return "" if ids.is_empty() else ids[(int(today.year) * 372 + int(today.month) * 31 + int(today.day)) % ids.size()]


func _record_against(id: String) -> String:
	var rows := MatchStats.for_villain(_rows, id)
	var won := rows.filter(func(row: Dictionary) -> bool: return row.won).size()
	if rows.is_empty():
		return "Gegen diesen Gegner hast du noch nie gespielt."
	if won == 0:
		return "Diesen Gegner hast du noch nie besiegt."
	return "Diesen Gegner hast du erst 1 Mal besiegt." if won == 1 else "Diesen Gegner hast du schon %d Mal besiegt." % won


# ---------------------------------------------------------------- coming and going

## Entrance: the entries slide in one after another.
func present() -> void:
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	for i in _entries.size():
		var node := _entries[i]
		if not node.has_meta("home"):
			node.set_meta("home", node.position)
		var target: Vector2 = node.get_meta("home")
		var from := Vector2.ZERO
		if target.y < 800.0:
			from.x = -studio_profile.einflug_weg if target.x < 800.0 else studio_profile.einflug_weg
		node.position = target + from
		node.modulate.a = 0.0
		var t := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position", target, studio_profile.einflug_dauer).set_delay(0.03 + i * 0.03)
		t.tween_property(node, "modulate:a", 1.0, 0.35).set_delay(0.03 + i * 0.03)


func leave() -> void:
	if has_node("CampaignScreen"):
		get_node("CampaignScreen").queue_free()
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.18)
	t.tween_callback(hide)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo or _covered():
		return
	var step := int(event.keycode == KEY_DOWN) - int(event.keycode == KEY_UP)
	if step != 0:
		_pick(_large[posmod(_large.find(_picked) + step, _large.size())])
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_picked.pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- actions

func _play() -> void:
	selection.enter_mode("play")
	leave()


func _training() -> void:
	selection.enter_mode("training")
	leave()


func _campaigns() -> void:
	if has_node("CampaignScreen"):
		return
	var screen := CampaignScreen.new()
	add_child(screen)
	screen.setup(self)


## Difficulty and additional rules of the next match.
func open_challenges() -> void:
	if has_node("ChallengeScreen"):
		return
	var screen := Challenges.new()
	add_child(screen)
	screen.setup(selection._db.scenario.get("challenges", {}), func(values: Dictionary, play: bool) -> void:
		selection._db.scenario["challenges"] = values.duplicate(true)
		if play:
			_play())


## Opens the Infinity Gauntlet screen on top of the menu.
func open_gauntlet() -> void:
	selection._open_gauntlet()


## Opens the Phoenix Five screen on top of the menu.
func open_phoenix() -> void:
	selection.open_phoenix()


## Interactive tutorial: a guided match against Ultron (tutorial_setup.gd).
func start_tutorial() -> void:
	if selection._launching:
		return
	var heroes := preload("res://scripts/core/tutorial_setup.gd").prepare(selection._db)
	selection._launching = true
	leave()
	await get_tree().process_frame
	await get_tree().process_frame
	selection._start.call(heroes)


## The rule book (rules_screen.gd) over the menu.
func open_rules() -> void:
	preload("res://scripts/view/rules/rules_screen.gd").open(self, selection._db)


## The online lobby (OnlineSession), from which its host starts a match for everybody.
func open_online() -> void:
	if has_node("OnlineLobby"):
		return
	var lobby := preload("res://scripts/view/menu/online_lobby.gd").new()
	add_child(lobby)
	lobby.setup(OnlineSession.of(ReleaseSessionService.lookup(selection)), selection)


func play_future_past() -> void:
	selection.enter_mode("days_of_future_past", "nimrod")
	leave()


func play_horsemen(prelude: bool) -> void:
	selection.enter_mode("prelude" if prelude else "survival", "horsemen" if prelude else "apocalypse")
	leave()


func play_score_attack() -> void:
	selection.enter_mode("score", "deadpool")
	leave()


func play_sinister_six() -> void:
	selection.enter_mode("play", "sinister_six")
	leave()


func _resume() -> void:
	selection.resume()


func _stats() -> void:
	selection._open_stats()


func _gallery() -> void:
	selection._open_hero_index()


func _options() -> void:
	selection._open_settings()


func _tv() -> void:
	selection.tv_requested.emit()
