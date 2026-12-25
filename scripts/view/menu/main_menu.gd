extends Control

static var studio_profile := preload("res://design/studio.tres")
## Main menu: the first screen. SPIELEN leads to the hero and villain selection,
## KAMPAGNE to the campaigns, TRAININGSRAUM to the selection in training mode.
## It lies over the selection (hero_selection.gd), which stays loaded underneath,
## so the phone remote and the selection keep working as before.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const CampaignScreen := preload("res://scripts/view/menu/campaign_screen.gd")
const Challenges := preload("res://scripts/view/menu/challenge_screen.gd")
const BIG := Vector2(500, 96)

## The hero selection underneath (hero_selection.gd).
var selection: Node
var _canvas: Control
var _entries: Array[Control] = []


func setup(p_selection: Node) -> void:
	selection = p_selection
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	MenuSky.add(self)
	var sweep := Sweep.new()
	sweep.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sweep)
	_canvas = Layout.make_canvas(self)
	_build()
	present()


func _build() -> void:
	var logo := preload("res://scripts/view/brand.gd").new()
	Layout.place(_canvas, logo, Rect2(70, 46, 330, 200))
	_entries.append(logo)
	var tag := Kit.label(_canvas, "STORYLINE HEROES", Rect2(80, 246, 420, 40), 30, Kit.GOLD, Kit.Draft.title)
	_entries.append(tag)
	var line := Kit.body(_canvas, "Kooperativ gegen die größten Schurken des Marvel-Universums.", Rect2(82, 284, 520, 26), 15)
	_entries.append(line)
	var main := [
		["SPIELEN", "Team wählen, Schurke wählen, los geht's", "attack", "gold", _play],
		["KAMPAGNE", "Phoenix Five, Infinity Gauntlet und mehr", "skull", "", _campaigns],
		["TRAININGSRAUM", "Situationen frei aufbauen und üben", "hero", "", _training],
	]
	for i in main.size():
		var e: Array = main[i]
		var b := _big_button(Rect2(70, 340 + i * (BIG.y + 16), BIG.x, BIG.y), e[0], e[1], e[2], e[3])
		b.pressed.connect(e[4])
		_entries.append(b)
	var small := [["FORTSETZEN", _resume], ["STATISTIKEN", _stats], ["GALERIE", _gallery], ["REGELN", open_rules], ["OPTIONEN", _options], ["TV-MODUS", _tv]]
	var session := ReleaseSessionService.lookup(selection)
	for i in small.size():
		var e: Array = small[i]
		var b := Kit.button(_canvas, e[0], Rect2(70 + i * 85, 688, 80, 46), 13, "flat" if i > 0 else "")
		b.pressed.connect(e[1])
		if i == 0:
			b.name = "Resume"
			b.disabled = session == null or not session.has_save()
			b.tooltip_text = "Kein Spielstand vorhanden" if b.disabled else "Letzte Partie fortsetzen"
		_entries.append(b)
	var rules := _big_button(Rect2(70, 754, BIG.x, BIG.y), "HERAUSFORDERUNGEN", "", "trophy", "")
	rules.name = "Challenges"
	var status := Kit.body(rules, Challenges.summary(selection._db.scenario.get("challenges", {})), Rect2(106, 56, 360, 26), 16)
	rules.pressed.connect(func():
		if has_node("ChallengeScreen"):
			return
		var screen := Challenges.new()
		add_child(screen)
		var apply := func(values: Dictionary, play: bool) -> void:
			selection._db.scenario["challenges"] = values.duplicate(true)
			status.text = Challenges.summary(values)
			if play:
				_play()
		screen.setup(selection._db.scenario.get("challenges", {}), apply))
	_entries.append(rules)
	var learn := _big_button(Rect2(620, 754, 450, BIG.y), "TUTORIAL", "Die Grundregeln gegen Ultron lernen", "hero", "")
	learn.name = "Tutorial"
	learn.pressed.connect(start_tutorial)
	_entries.append(learn)
	var online := _big_button(Rect2(1090, 754, 450, BIG.y), "ONLINE", "Mit Freunden spielen · Testversion", "team", "")
	online.name = "Online"
	online.pressed.connect(open_online)
	_entries.append(online)
	_entries.append(_daily_card())
	_entries.append(_career_card())
	_entries.append(_campaign_card())


func _big_button(rect: Rect2, title: String, subtitle: String, icon: String, style: String) -> Button:
	var b := Kit.button(_canvas, "", rect, 30, style)
	var dark := style == "gold"
	Kit.icon(b, icon, Rect2(26, 20, 56, 56), Kit.INK if dark else Kit.WHITE)
	Kit.label(b, title, Rect2(104, 10, 360, 48), 40, Kit.INK if dark else Kit.WHITE, Kit.Draft.title)
	Kit.body(b, subtitle, Rect2(106, 56, 360, 24), 15, Color("#3a2a00") if dark else Kit.PALE)
	b.draw.connect(func() -> void:
		var c := Kit.INK if dark else Kit.WHITE
		b.draw_polyline(PackedVector2Array([Vector2(rect.size.x - 54, 34), Vector2(rect.size.x - 40, 48), Vector2(rect.size.x - 54, 62)]), c, 5, true))
	b.mouse_entered.connect(func():
		b.create_tween().tween_property(b, "position:x", rect.position.x + studio_profile.hover_versatz, studio_profile.hover_dauer).set_trans(Tween.TRANS_CUBIC))
	b.mouse_exited.connect(func():
		b.create_tween().tween_property(b, "position:x", rect.position.x, studio_profile.hover_dauer).set_trans(Tween.TRANS_CUBIC))
	return b


## A villain that changes every day; one click starts the selection against it.
func _daily_card() -> Control:
	var db: ContentDB = selection._db
	var ids: Array = db.villains.keys().filter(func(id: String) -> bool:
		return not db.villains[id].get("campaign_only", false) and not db.villains[id].has("mode") and id != Campaign.FINAL_OPPONENT)
	ids.sort()
	var box := Kit.box(_canvas, Rect2(620, 340, 390, 394), Kit.DEEP, Color(Kit.SCARLET, 0.55), 14)
	if ids.is_empty():
		return box
	var today := Time.get_date_dict_from_system()
	var id: String = ids[(int(today.year) * 372 + int(today.month) * 31 + int(today.day)) % ids.size()]
	Kit.heading(box, "GEGNER DES TAGES", Vector2(20, 14))
	var art := Kit.portrait(box, id, Rect2(100, 50, 190, 248))
	art.pivot_offset = art.size * 0.5
	var bob := art.create_tween().set_loops()
	bob.tween_property(art, "rotation", 0.02, 1.6).set_trans(Tween.TRANS_SINE)
	bob.tween_property(art, "rotation", -0.02, 1.6).set_trans(Tween.TRANS_SINE)
	Kit.label(box, str(db.villains[id].name).to_upper(), Rect2(10, 304, 370, 30), 26, Kit.WHITE, Kit.Draft.title, true)
	var go := Kit.button(box, "HERAUSFORDERN", Rect2(95, 340, 200, 42), 16, "ruby")
	go.tooltip_text = "Team wählen und gegen %s antreten" % db.villains[id].name
	go.pressed.connect(func():
		selection.enter_mode("play", id)
		leave())
	return box


## Agent rank and the next goal from the statistics.
func _career_card() -> Control:
	var rows := MatchStats.normalize(MatchHistory.load_history())
	var r := MatchStats.rank(rows)
	var box := Kit.box(_canvas, Rect2(1040, 340, 500, 196), Kit.PANEL, Color(Kit.GOLD, 0.55), 14)
	Kit.heading(box, "DEINE KARRIERE", Vector2(22, 16))
	Kit.label(box, "STUFE %d" % int(r.level), Rect2(24, 50, 200, 40), 34, Kit.GOLD, Kit.Draft.title)
	Kit.label(box, str(r.name).to_upper(), Rect2(200, 56, 280, 32), 26, Kit.WHITE, Kit.Draft.title)
	Kit.bar(box, Rect2(24, 98, 452, 14), float(r.into) / float(r.needed), Kit.GOLD, 0.6)
	var goal: Array = MatchStats.next_goals(MatchStats.achievements(rows), 1)
	var text := "Nächstes Ziel: %s · %s" % [goal[0].title, MatchStats.target_text(goal[0], int(goal[0].next))] if not goal.is_empty() else ""
	Kit.body(box, "%d / %d XP\n%s" % [r.into, r.needed, text], Rect2(24, 118, 452, 60), 14)
	Kit.on_click(box, _stats)
	box.tooltip_text = "Statistiken öffnen"
	Kit.hover_lift(box)
	return box


## Progress of a running Infinity Gauntlet campaign, or an invitation to start one.
func _campaign_card() -> Control:
	var state := Campaign.load_point()
	var box := Kit.box(_canvas, Rect2(1040, 552, 500, 182), Kit.DEEP, Color(Kit.SCARLET, 0.5), 14)
	Kit.heading(box, "INFINITY GAUNTLET", Vector2(22, 16))
	if state.is_empty():
		Kit.body(box, "Vier Kämpfe, sechs Infinity-Steine und am Ende Thanos. Bereit für die Kampagne?", Rect2(24, 52, 452, 50), 15, Kit.WHITE)
	else:
		var battle: int = state.opponents.size() + 1
		Kit.label(box, "KAMPF %d VON 4" % battle if battle < 4 else "FINALE GEGEN THANOS", Rect2(24, 50, 300, 32), 24, Kit.WHITE, Kit.Draft.title)
		Kit.body(box, "Thanos hat %d von 6 Steinen." % state.stones.size(), Rect2(24, 82, 452, 24), 15)
	var go := Kit.button(box, "WEITERKÄMPFEN" if not state.is_empty() else "ZUR KAMPAGNE", Rect2(24, 114, 230, 48), 17, "ruby")
	go.pressed.connect(func(): open_gauntlet() if not state.is_empty() else _campaigns())
	return box


## Entrance: logo pops, entries slide in one after another.
func present() -> void:
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	for i in _entries.size():
		var node := _entries[i]
		var target := node.position
		node.position = target + Vector2(-studio_profile.einflug_weg if target.x < 800 else studio_profile.einflug_weg, 0)
		node.modulate.a = 0.0
		var t := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position", target, studio_profile.einflug_dauer).set_delay(0.05 + i * 0.05)
		t.tween_property(node, "modulate:a", 1.0, 0.35).set_delay(0.05 + i * 0.05)


func leave() -> void:
	if has_node("CampaignScreen"):
		get_node("CampaignScreen").queue_free()
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.18)
	t.tween_callback(hide)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and not has_node("ChallengeScreen") and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER:
		get_viewport().set_input_as_handled()
		_play()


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


## The online lobby (OnlineSession). Its host goes on like for any match; the solo mode is none for friends.
func open_online() -> void:
	if has_node("OnlineLobby"):
		return
	var lobby := preload("res://scripts/view/menu/online_lobby.gd").new()
	add_child(lobby)
	lobby.setup(OnlineSession.of(ReleaseSessionService.lookup(selection)))
	lobby.chosen.connect(func() -> void:
		selection._db.scenario.get("challenges", {}).erase("solo")
		_play())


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


## Slow light that sweeps across the skyline.
class Sweep extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta * 0.08, 1.0)
		queue_redraw()

	func _draw() -> void:
		var x := lerpf(-size.x * 0.4, size.x * 1.2, _t)
		var band := PackedVector2Array([Vector2(x, 0), Vector2(x + 160, 0), Vector2(x - 140, size.y), Vector2(x - 300, size.y)])
		draw_colored_polygon(band, Color(1, 0.92, 0.7, 0.045))
