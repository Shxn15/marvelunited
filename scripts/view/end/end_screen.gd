extends Control
## End of a match in the style of the main menu and the statistics: the result
## slams in, then the match numbers count up, the XP bar fills (with level-ups),
## broken records get a stamp and new achievement tiers are listed.
## The HUD creates it hidden; present(game) builds and plays it once.
## WIP: with WipSettings.COMIC_END a victory or defeat is laid out by ComicEnd instead of the
## three panels, and WipSettings.END_IMPACT plays the villain's impact pictures before it.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Parts := preload("res://scripts/view/end/end_parts.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const RIGHT := Rect2(1060, 236, 500, 560)

signal next_requested
signal menu_requested

var report: Dictionary = {}
## False for training and unrecorded matches: no XP then.
var counted := false
var level_label: Label
var xp_bar: Kit.FillBar
var next_button: Button
var _canvas: Control
var _xp_text: Label
var _rank_name: Label
var _shown_level := 0
var _session: ReleaseSessionService
var game_tutorial := false
## The bot has played the greater part of it alone: no XP either.
var by_bot := false
## Only a test in the training room (DevStage): the one button leads back there.
var way_back := Callable()
var impact: EndImpact
var _comic: ComicEnd
## Where the news of a new level pop up, beside `level_label`.
var _level_spot := Vector2(330, 84)
## The rest of the HUD, out of sight behind the comic end screen: [node, visibility layer].
var _hidden: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	visibility_changed.connect(func() -> void:
		if not visible:
			_hide_hud(false)
			if is_instance_valid(impact):
				impact.queue_free())


## Shows the screen at once and builds it a frame later, once main.gd has
## recorded the match in the history.
func present(game: GameController) -> void:
	show()
	modulate.a = 0.0
	_build.call_deferred(game)


func _build(game: GameController) -> void:
	if not is_instance_valid(game) or not visible:
		return
	for child in get_children():
		child.queue_free()
	_hide_hud(false)
	_comic = null
	_level_spot = Vector2(330, 84)
	_session = ReleaseSessionService.lookup(self)
	game_tutorial = game.tutorial_mode()
	by_bot = game.played_by_bot() and not game.training_mode()
	_load_report(game)
	var won := game.won
	var scoring := not game.score.is_empty()
	if not scoring and not (game.prelude and game.prelude.finished) and WipSettings.enabled(WipSettings.COMIC_END):
		_build_comic(game)
		return
	var accent := Kit.WIN if won or scoring else Kit.LOSS
	var sky := MenuSky.add(self, 0.42)
	sky.self_modulate.a = 0.93
	var burst := Parts.Burst.new()
	burst.color = accent
	add_child(burst)
	burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	burst.offset_bottom = -400
	burst.offset_top = -200
	burst.create_tween().tween_property(burst, "power", 1.0, 0.6).set_delay(0.15)
	var bits := Parts.Particles.new()
	bits.colors = [Kit.GOLD, Kit.WHITE, Color("#59c9ff"), Kit.SCARLET] if won or scoring else [Color("#ff6a3c"), Color("#ffb347"), Kit.LOSS]
	bits.rising = not (won or scoring)
	add_child(bits)
	bits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Layout.make_canvas(self)
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)
	if game.prelude and game.prelude.finished:
		preload("res://scripts/view/horsemen/recap.gd").present(_canvas,game)
		_buttons(game)
		return
	if scoring:
		preload("res://scripts/view/deadpool/score_final.gd").present(_canvas, game)
		_career_panel()
		_buttons(game)
		return
	var title := _title(game)
	var line := game.game_over_reason
	for part in _campaign_notes(game):
		line += "   ·   " + part
	Parts.slam(_canvas, title, Rect2(100, 22, 1400, 150), 128 if title.length() < 12 else 96, accent, 0.12, _canvas)
	var reason := Kit.body(_canvas, line, Rect2(250, 170, 1100, 50), 19, Kit.WHITE)
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.appear(reason, 0.45)
	_sound("bam", 0.12)
	_match_panel(game, accent)
	_stats_panel(game)
	_career_panel()
	_buttons(game)


func _title(game: GameController) -> String:
	var last := game.gauntlet.enabled and not game.gauntlet.can_continue()
	if PhoenixCampaign.active(game):
		last = PhoenixCampaign.checkpoint(game).is_empty()
	if last:
		return "KAMPAGNE GEWONNEN" if game.won else "KAMPAGNE VERLOREN"
	return "SIEG!" if game.won else "NIEDERLAGE"


## How far the campaign has come.
func _campaign_notes(game: GameController) -> PackedStringArray:
	var notes := PackedStringArray()
	if game.gauntlet.enabled:
		notes.append("Steine %d / 6" % game.gauntlet.stones.size())
		notes.append("Power-ups %d" % game.gauntlet.unlocked.size())
	if PhoenixCampaign.active(game):
		notes.append("Phoenix Five: Kampf %d von 5" % PhoenixCampaign.battle(game))
	return notes


# ---------------------------------------------------------------- comic style

func _build_comic(game: GameController) -> void:
	modulate.a = 1.0
	var villain := EndImpact.face(game)
	_comic = ComicEnd.new(game.won, _sound)
	add_child(_comic)
	_canvas = _comic.canvas()
	# The whole pair, and without the name of the campaign.
	var foe := str(game.db.villains.get(game.villain.id, {}).get("name", game.villain.name)).get_slice(" (", 0)
	var several := game.six != null or " & " in foe
	var beaten := game.won and (game.six != null or game.villain.health <= 0)
	var role := "%s %s" % [foe, "BESIEGT" if beaten else "GEWINNEN" if several else "GEWINNT"]
	if game.won and not beaten:
		role = "DIE HELDEN GEWINNEN"
	var reason := game.game_over_reason
	if game.won and reason == "%s wurde besiegt!" % game.villain.name:
		reason = "Letzter Treffer: " + game.active_hero().name
	_comic.headline(game.active_hero().id if game.won else villain, _title(game), role, reason, villain)
	_comic.team(MatchStats.summary(game).heroes)
	_comic.numbers(_match_numbers(game))
	_comic.career(report.rank_before, int(report.xp) if counted else -1, report.records)
	level_label = _comic.level_label
	_level_spot = level_label.position + Vector2(300, -14)
	_rank_name = _comic.rank_name
	xp_bar = _comic.xp_bar
	_xp_text = null
	_shown_level = int(report.rank_before.level)
	xp_bar.ratio = float(report.rank_before.into) / float(report.rank_before.needed)
	_comic.xp_bar.kept = xp_bar.ratio
	if counted:
		_fill_xp(report.rank_before, report.rank_after)
		_comic.news(_news(game))
	else:
		_comic.note(_not_counted())
	_buttons(game)
	_play_impact(game, villain)


## What is worth a line: the campaign, the first victory over a villain, how close it was,
## new achievements or the next one.
func _news(game: GameController) -> Array:
	var lines := []
	var notes := _campaign_notes(game)
	if not notes.is_empty():
		lines.append(["", " · ".join(notes), Kit.WHITE])
	if report.get("first_win", false):
		lines.append(["trophy", "Erster Sieg gegen diesen Schurken!", Kit.GOLD])
	if not game.won and game.six == null and game.villain.health > 0:
		lines.append(["life", "%s hatte noch %d von %d Leben" % [game.villain.name, game.villain.health, game.villain.max_health], Color("#ffc9b4")])
	for a: Dictionary in report.get("tiers", []):
		lines.append([a.icon, "Neuer Erfolg: %s · %s" % [a.title, Kit.TIER_NAMES[a.tier]], Kit.TIERS[a.tier]])
	if report.get("tiers", []).is_empty():
		var goal := _next_goal()
		if not goal.is_empty():
			lines.append(["star", goal, Color("#7fa9c9") if game.won else Color("#c98d80")])
	return lines


## The impact pictures cover the screen that is ready below them and starts when they let it be seen.
func _play_impact(game: GameController, villain: String) -> void:
	if not WipSettings.enabled(WipSettings.END_IMPACT) or not EndImpact.ready_for(villain):
		_hide_hud(true)
		return
	_comic.hide()
	_comic.process_mode = Node.PROCESS_MODE_DISABLED
	impact = EndImpact.new(villain, game.won)
	impact.revealed.connect(func() -> void:
		_comic.show()
		_comic.process_mode = Node.PROCESS_MODE_INHERIT
		_hide_hud(true)
		_sound("turn_crash", 0.0, EndImpact.studio_profile.impact_lautstaerke)
		_sound("hit", 0.0))
	impact.finished.connect(func() -> void: next_button.grab_focus.call_deferred())
	impact.z_index = 40
	add_child(impact)
	_sound("card_swish", 0.0)


## Bars, cards and buttons of the match would shine through; the table alone stays behind.
func _hide_hud(on: bool) -> void:
	for entry: Array in _hidden:
		if is_instance_valid(entry[0]):
			entry[0].visibility_layer = entry[1]
	_hidden.clear()
	if on and visible and is_instance_valid(_comic):
		for node in get_parent().get_children():
			if node is CanvasItem and node != self:
				_hidden.append([node, node.visibility_layer])
				node.visibility_layer = 0


func _load_report(game: GameController) -> void:
	var rows := MatchStats.normalize(MatchHistory.load_history())
	var id := MatchHistory.match_id(game)
	var index := -1
	for i in rows.size():
		if rows[i].id == id:
			index = i
	# The bot may have ended a match again that the player has already ended without it.
	counted = index >= 0 and not by_bot
	var row: Dictionary = rows[index] if counted else MatchStats.normalize([MatchHistory.row(game, game.won)])[0]
	if counted:
		rows.remove_at(index)
	report = MatchStats.match_report(rows, row)


# ---------------------------------------------------------------- panels

func _match_panel(game: GameController, accent: Color) -> void:
	var box := Kit.box(_canvas, Rect2(40, 236, 480, 560), Kit.PANEL, Color(accent, 0.6), 16)
	Kit.heading(box, "DER GEGNER", Vector2(24, 18))
	var won := game.won
	var art := Kit.portrait(box, game.villain.id, Rect2(24, 56, 200, 262), "dim" if won else "")
	art.pivot_offset = art.size * 0.5
	if not won:
		var bob := art.create_tween().set_loops()
		bob.tween_property(art, "scale", Vector2.ONE * 1.03, 0.9).set_trans(Tween.TRANS_SINE)
		bob.tween_property(art, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
	Kit.label(box, game.villain.name.to_upper(), Rect2(240, 58, 220, 70), 32, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, "Lebenspunkte übrig", Rect2(242, 134, 220, 20), 13)
	Kit.label(box, "%d / %d" % [game.villain.health, game.villain.max_health], Rect2(242, 152, 220, 34), 28, Kit.LOSS)
	Kit.bar(box, Rect2(242, 192, 214, 12), float(game.villain.health) / maxf(1.0, game.villain.max_health), Kit.LOSS, 0.7)
	if counted and report.get("first_win", false):
		Kit.body(box, "Erster Sieg gegen diesen Schurken!", Rect2(242, 220, 220, 44), 15, Kit.GOLD)
	Parts.stamp(box, "BESIEGT" if won else "TRIUMPHIERT", Vector2(124, 282), 30, Kit.GOLD if won else Kit.LOSS, -0.18, 0.9)
	Kit.heading(box, "DEIN TEAM", Vector2(24, 344))
	var n := game.heroes.size()
	var w := minf(100.0, (432.0 - (n - 1) * 12.0) / n)
	for i in n:
		var hero: HeroState = game.heroes[i]
		var x := 24 + i * (w + 12)
		var p := Kit.portrait(box, hero.id, Rect2(x, 382, w, w * 1.3), "dim" if hero.ko else "selected" if won else "")
		Kit.appear(p, 0.6 + i * 0.08)
		Kit.label(box, hero.name.to_upper(), Rect2(x - 8, 388 + w * 1.3, w + 16, 22), 14, Kit.WHITE, null, true)
	Kit.appear(box, 0.35)


func _stats_panel(game: GameController) -> void:
	var box := Kit.box(_canvas, Rect2(540, 236, 500, 560), Kit.DEEP, Color(Kit.RIM, 0.6), 16)
	Kit.heading(box, "STATISTIK DER PARTIE", Vector2(24, 18))
	var tiles := _match_numbers(game)
	for i in tiles.size():
		var t: Array = tiles[i]
		Kit.tile(box, Rect2(24 + (i % 3) * 154, 58 + floori(i / 3.0) * 172, 144, 160), t[0], t[1], float(t[2]), t[3], 0.7 + i * 0.08)
	Kit.heading(box, "ERFOLGE", Vector2(24, 410))
	var tiers: Array = report.get("tiers", []) if counted else []
	if tiers.is_empty():
		var hint := _next_goal() if counted else ""
		Kit.body(box, hint if not hint.is_empty() else "Diesmal keine neue Stufe.", Rect2(26, 446, 450, 60), 15)
	for i in mini(3, tiers.size()):
		var a: Dictionary = tiers[i]
		var row := Kit.box(box, Rect2(24, 444 + i * 36, 452, 32), Color(Kit.TIERS[a.tier], 0.18), Kit.TIERS[a.tier], 8)
		Kit.icon(row, a.icon, Rect2(8, 4, 24, 24), Kit.TIERS[a.tier])
		Kit.label(row, "%s · %s" % [a.title.to_upper(), Kit.TIER_NAMES[a.tier].to_upper()], Rect2(42, 2, 400, 28), 18, Kit.WHITE)
		Kit.appear(row, 2.6 + i * 0.2)
	Kit.appear(box, 0.45)
	if WipSettings.enabled(WipSettings.SUMMARY):
		var details := Kit.button(box, "TEAMDETAILS", Rect2(330, 12, 146, 34), 15)
		details.name = "TeamDetails"
		details.pressed.connect(_show_details.bind(game))


## [icon, caption, value, text of a value]
func _match_numbers(game: GameController) -> Array:
	var seconds := int(game.elapsed_ms() / 1000.0)
	var damage := maxi(0, game.villain.max_health - game.villain.health)
	var ko := 0
	for hero: HeroState in game.heroes:
		ko += int(MatchStats.hero_row(game, hero).ko)
	return [
		["clock", "Dauer", seconds, func(v: float) -> String: return MatchStats.clock(roundi(v))],
		["civilian", "Gerettet", game.rescued_total, Kit.int_text],
		["thug", "Handlanger", game.defeated_total, Kit.int_text],
		["mission", "Missionen", game.missions_completed, func(v: float) -> String: return "%d/%d" % [roundi(v), game.missions.size()] if not game.missions.is_empty() else "–"],
		["attack", "Schaden", damage, Kit.int_text],
		["skull", "K.O.", ko, Kit.int_text],
	]


func _next_goal() -> String:
	var goal := MatchStats.next_goals(MatchStats.achievements(MatchStats.normalize(MatchHistory.load_history())), 1)
	return "" if goal.is_empty() else "Nächstes Ziel: %s · %s" % [goal[0].title, MatchStats.target_text(goal[0], int(goal[0].next))]


func _show_details(game: GameController) -> void:
	var panel := Kit.box(_canvas, Rect2(445, 222, 700, 578), Kit.DEEP, Kit.GOLD, 16)
	panel.name = "TeamReport"
	panel.z_index = 32
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var content := VBoxContainer.new()
	panel.add_child(content)
	content.position = Vector2(28, 28)
	content.size.x = 644
	preload("res://scripts/view/match_summary.gd").fill(content, game)
	var close := Kit.button(panel, "ZURÜCK", Rect2(530, 500, 140, 50), 17, "gold")
	close.pressed.connect(panel.queue_free)
	Kit.appear(panel, 0.0)


func _career_panel() -> void:
	var box := Kit.box(_canvas, RIGHT, Kit.PANEL, Color(Kit.GOLD, 0.6), 16)
	Kit.heading(box, "KARRIERE", Vector2(24, 18))
	var before: Dictionary = report.rank_before
	var after: Dictionary = report.rank_after
	_shown_level = int(before.level)
	level_label = Kit.label(box, "STUFE %d" % _shown_level, Rect2(24, 50, 240, 52), 44, Kit.GOLD, Kit.Draft.title)
	level_label.pivot_offset = Vector2(80, 26)
	_rank_name = Kit.label(box, str(before.name).to_upper(), Rect2(250, 60, 226, 36), 26, Kit.WHITE, Kit.Draft.title)
	_rank_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	xp_bar = Kit.FillBar.new()
	xp_bar.color = Kit.GOLD
	Layout.place(box, xp_bar, Rect2(24, 108, 452, 18))
	xp_bar.ratio = float(before.into) / float(before.needed)
	_xp_text = Kit.label(box, "%d / %d XP" % [before.into, before.needed], Rect2(24, 130, 300, 24), 16, Kit.PALE)
	var gain := Kit.label(box, "", Rect2(300, 126, 176, 34), 28, Kit.GOLD)
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if counted:
		var count := gain.create_tween()
		count.tween_interval(1.2)
		count.tween_method(func(v: float) -> void: gain.text = "+%d XP" % roundi(v), 0.0, float(report.xp), 1.0)
		var y := 166.0
		for i in report.parts.size():
			var part: Dictionary = report.parts[i]
			if i > 0 and int(part.xp) == 0:
				continue
			var l := Kit.body(box, part.title, Rect2(26, y, 330, 22), 14, Kit.WHITE)
			var v := Kit.label(box, "+%d" % part.xp, Rect2(360, y - 2, 116, 24), 18, Kit.GOLD)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			Kit.appear(l, 1.2 + i * 0.12, 8)
			Kit.appear(v, 1.2 + i * 0.12, 8)
			y += 24
		_fill_xp(before, after)
	else:
		Kit.body(box, _not_counted(), Rect2(26, 168, 450, 80), 15, Kit.WHITE)
	Kit.heading(box, "REKORDE", Vector2(24, 284))
	var records: Array = report.records
	for i in records.size():
		var r: Dictionary = records[i]
		var y := 320.0 + i * 56
		var row := Kit.box(box, Rect2(24, y, 452, 48), Kit.DEEP, Color(Kit.GOLD if r.broken and counted else Kit.RIM, 0.6), 10)
		Kit.label(row, str(r.title).to_upper(), Rect2(14, 2, 250, 24), 16, Kit.PALE)
		Kit.label(row, r.text, Rect2(14, 20, 150, 28), 24, Kit.WHITE)
		var best := Kit.body(row, "Bisher: %s" % r.best_text, Rect2(150, 26, 140, 20), 13)
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Kit.appear(row, 2.0 + i * 0.12)
		if r.broken and counted:
			Parts.stamp(row, "NEUER REKORD!", Vector2(372, 24), 18, Kit.GOLD, -0.06, 2.9 + i * 0.25)
			_sound("hit", 2.9 + i * 0.25)
	Kit.appear(box, 0.55)


func _not_counted() -> String:
	return "Tutorial geschafft! Du kennst jetzt Karten, Symbole, Missionen und den Schurkenzug – bereit für deine erste echte Partie." if game_tutorial \
		else "Diese Partie hat zum größten Teil der Bot allein gespielt. Sie zählt nicht für die Karriere." if by_bot \
		else "Trainingspartien zählen nicht für die Karriere."


## Fills the bar from the old rank to the new one, one level at a time.
func _fill_xp(before: Dictionary, after: Dictionary) -> void:
	var t := xp_bar.create_tween()
	t.tween_interval(1.5)
	var level := int(before.level)
	while level < int(after.level):
		t.tween_property(xp_bar, "ratio", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC)
		var reached := level + 1
		t.tween_callback(_level_up.bind(reached))
		t.tween_property(xp_bar, "ratio", 0.0, 0.0)
		if xp_bar is ComicEnd.SlantBar:
			t.tween_property(xp_bar, "kept", 0.0, 0.0)
		level = reached
	t.tween_property(xp_bar, "ratio", float(after.into) / float(after.needed), 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		if _xp_text != null:
			_xp_text.text = "%d / %d XP" % [after.into, after.needed]
		_rank_name.text = str(after.name).to_upper())


func _level_up(level: int) -> void:
	_shown_level = level
	level_label.text = "STUFE %d" % level
	var pop := level_label.create_tween()
	pop.tween_property(level_label, "scale", Vector2.ONE * 1.35, 0.12).set_trans(Tween.TRANS_BACK)
	pop.tween_property(level_label, "scale", Vector2.ONE, 0.2)
	var box := level_label.get_parent() as Control
	var banner := Parts.stamp(box, "STUFE AUFGESTIEGEN!", _level_spot, 24, Kit.GOLD, -0.05, 0.0)
	banner.name = "LevelUp"
	var fade := banner.create_tween()
	fade.tween_interval(1.8)
	fade.tween_property(banner, "modulate:a", 0.0, 0.4)
	fade.tween_callback(banner.queue_free)
	var rank: Dictionary = report.rank_after
	if level == int(rank.level) and str(rank.name) != str(report.rank_before.name):
		var promoted := Parts.stamp(box, "NEUER RANG: %s" % str(rank.name).to_upper(), _level_spot + Vector2(0, 48), 18, Kit.WHITE, 0.03, 0.35)
		var gone := promoted.create_tween()
		gone.tween_interval(2.4)
		gone.tween_property(promoted, "modulate:a", 0.0, 0.4)
	_sound("mission", 0.0)
	Parts.quake(box, 6.0)


func _buttons(game: GameController) -> void:
	var menu := _button("HAUPTMENÜ", Rect2(926, 808, 228, 58) if _comic else Rect2(900, 818, 250, 62), 21, "flat")
	menu.name = "MainMenu"
	menu.pressed.connect(func() -> void: menu_requested.emit())
	var caption := "ZUM FINALE" if game.prelude and game.prelude.finished else "NOCHMAL SPIELEN"
	if game.gauntlet.enabled:
		caption = "NÄCHSTE PARTIE" if game.gauntlet.can_continue() else "NEUE KAMPAGNE"
	if PhoenixCampaign.active(game):
		caption = "NEUE KAMPAGNE" if PhoenixCampaign.checkpoint(game).is_empty() else "NÄCHSTER KAMPF"
	next_button = _button(caption + "   »", Rect2(1166, 798, 394, 76) if _comic else Rect2(1170, 818, 390, 62), 24, "gold")
	next_button.name = "Next"
	next_button.pressed.connect(func() -> void:
		if way_back.is_valid():
			way_back.call()
		elif game_tutorial:
			menu_requested.emit()
		else:
			next_requested.emit())
	if game_tutorial:
		next_button.text = "ZUM HAUPTMENÜ   »"
		menu.hide()
	if way_back.is_valid():
		next_button.text = "ZURÜCK ZUM TRAINING   »"
		menu.hide()
	var online := OnlineSession.of(_session) if _session != null else null
	if online != null and online.in_match() and online.role == OnlineSession.Role.GUEST:
		# The next match is up to the host and then comes by itself.
		next_button.text = "WARTE AUF %s …" % online.name_of(OnlineSession.HOST).to_upper()
		next_button.disabled = true
		next_button.add_theme_font_size_override("font_size", TableStyle.fit(next_button.text, next_button.get_theme_font("font"),
			next_button.get_theme_font_size("font_size"), next_button.size.x - 60.0))
	var peek := _button("BRETT ANSEHEN", Rect2(48, 808, 258, 58) if _comic else Rect2(40, 818, 230, 62), 18, "flat")
	peek.tooltip_text = "Auswertung ausblenden, solange die Maustaste gedrückt ist"
	peek.button_down.connect(_peek.bind(true))
	peek.button_up.connect(_peek.bind(false))
	if _comic and WipSettings.enabled(WipSettings.SUMMARY):
		var details := _button("TEAMDETAILS", Rect2(318, 808, 214, 58), 18, "flat")
		details.name = "TeamDetails"
		details.pressed.connect(_show_details.bind(game))
		Kit.appear(details, 0.5)
	for b: Control in [peek, menu, next_button]:
		Kit.appear(b, 0.5 if _comic else 1.0)
	next_button.grab_focus.call_deferred()


## In the comic style nothing but the table is left while the button is held.
func _peek(on: bool) -> void:
	modulate.a = 1.0 if not on else 0.0 if _comic else 0.08


func _button(text: String, rect: Rect2, fs: int, style: String) -> Button:
	return _comic.button(text, rect, style == "gold") if _comic else Kit.button(_canvas, text, rect, fs, style)


func _sound(key: String, delay: float, db := 0.0) -> void:
	if _session == null:
		return
	if delay <= 0.0:
		_session.sound(key, db)
		return
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if is_instance_valid(_session):
			_session.sound(key, db))
