extends Control
## End of a match in the style of the main menu and the statistics: the result
## slams in, then the match numbers count up, the XP bar fills (with level-ups),
## broken records get a stamp and new achievement tiers are listed.
## The HUD creates it hidden; present(game) builds and plays it once.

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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()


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
	_session = ReleaseSessionService.lookup(self)
	game_tutorial = game.tutorial_mode()
	by_bot = game.played_by_bot() and not game.training_mode()
	_load_report(game)
	var won := game.won
	var scoring := not game.score.is_empty()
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
	var title := "SIEG!" if won else "NIEDERLAGE"
	var line := game.game_over_reason
	if game.gauntlet.enabled:
		var run := game.gauntlet
		if not run.can_continue():
			title = "KAMPAGNE GEWONNEN" if won else "KAMPAGNE VERLOREN"
		line += "   ·   Steine %d / 6   ·   Power-ups %d" % [run.stones.size(), run.unlocked.size()]
	if PhoenixCampaign.active(game):
		if PhoenixCampaign.checkpoint(game).is_empty():
			title = "KAMPAGNE GEWONNEN" if won else "KAMPAGNE VERLOREN"
		line += "   ·   Phoenix Five: Kampf %d von 5" % PhoenixCampaign.battle(game)
	Parts.slam(_canvas, title, Rect2(100, 22, 1400, 150), 128 if title.length() < 12 else 96, accent, 0.12, _canvas)
	var reason := Kit.body(_canvas, line, Rect2(250, 170, 1100, 50), 19, Kit.WHITE)
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.appear(reason, 0.45)
	_sound("bam", 0.12)
	_match_panel(game, accent)
	_stats_panel(game)
	_career_panel()
	_buttons(game)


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
	var seconds := int(game.elapsed_ms() / 1000.0)
	var damage := maxi(0, game.villain.max_health - game.villain.health)
	var ko := 0
	for hero: HeroState in game.heroes:
		ko += int(MatchStats.hero_row(game, hero).ko)
	var tiles := [
		["clock", "Dauer", seconds, func(v: float) -> String: return MatchStats.clock(roundi(v))],
		["civilian", "Gerettet", game.rescued_total, Kit.int_text],
		["thug", "Handlanger", game.defeated_total, Kit.int_text],
		["mission", "Missionen", game.missions_completed, func(v: float) -> String: return "%d/%d" % [roundi(v), game.missions.size()]],
		["attack", "Schaden", damage, Kit.int_text],
		["skull", "K.O.", ko, Kit.int_text],
	]
	for i in tiles.size():
		var t: Array = tiles[i]
		Kit.tile(box, Rect2(24 + (i % 3) * 154, 58 + floori(i / 3.0) * 172, 144, 160), t[0], t[1], float(t[2]), t[3], 0.7 + i * 0.08)
	Kit.heading(box, "ERFOLGE", Vector2(24, 410))
	var tiers: Array = report.get("tiers", []) if counted else []
	if tiers.is_empty():
		var goal: Array = []
		if counted:
			goal = MatchStats.next_goals(MatchStats.achievements(MatchStats.normalize(MatchHistory.load_history())), 1)
		var hint := "Nächstes Ziel: %s · %s" % [goal[0].title, MatchStats.target_text(goal[0], int(goal[0].next))] if not goal.is_empty() else "Diesmal keine neue Stufe."
		Kit.body(box, hint, Rect2(26, 446, 450, 60), 15)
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
		var note := "Tutorial geschafft! Du kennst jetzt Karten, Symbole, Missionen und den Schurkenzug – bereit für deine erste echte Partie." if game_tutorial \
			else "Diese Partie hat zum größten Teil der Bot allein gespielt. Sie zählt nicht für die Karriere." if by_bot \
			else "Trainingspartien zählen nicht für die Karriere."
		Kit.body(box, note, Rect2(26, 168, 450, 80), 15, Kit.WHITE)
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
		level = reached
	t.tween_property(xp_bar, "ratio", float(after.into) / float(after.needed), 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		_xp_text.text = "%d / %d XP" % [after.into, after.needed]
		_rank_name.text = str(after.name).to_upper())


func _level_up(level: int) -> void:
	_shown_level = level
	level_label.text = "STUFE %d" % level
	var pop := level_label.create_tween()
	pop.tween_property(level_label, "scale", Vector2.ONE * 1.35, 0.12).set_trans(Tween.TRANS_BACK)
	pop.tween_property(level_label, "scale", Vector2.ONE, 0.2)
	var box := level_label.get_parent() as Control
	var banner := Parts.stamp(box, "STUFE AUFGESTIEGEN!", Vector2(330, 84), 24, Kit.GOLD, -0.05, 0.0)
	banner.name = "LevelUp"
	var fade := banner.create_tween()
	fade.tween_interval(1.8)
	fade.tween_property(banner, "modulate:a", 0.0, 0.4)
	fade.tween_callback(banner.queue_free)
	var rank: Dictionary = report.rank_after
	if level == int(rank.level) and str(rank.name) != str(report.rank_before.name):
		var promoted := Parts.stamp(box, "NEUER RANG: %s" % str(rank.name).to_upper(), Vector2(330, 132), 18, Kit.WHITE, 0.03, 0.35)
		var gone := promoted.create_tween()
		gone.tween_interval(2.4)
		gone.tween_property(promoted, "modulate:a", 0.0, 0.4)
	_sound("mission", 0.0)
	Parts.quake(box, 6.0)


func _buttons(game: GameController) -> void:
	var menu := Kit.button(_canvas, "HAUPTMENÜ", Rect2(900, 818, 250, 62), 21, "flat")
	menu.name = "MainMenu"
	menu.pressed.connect(func() -> void: menu_requested.emit())
	var caption := "ZUM FINALE" if game.prelude and game.prelude.finished else "NOCHMAL SPIELEN"
	if game.gauntlet.enabled:
		caption = "NÄCHSTE PARTIE" if game.gauntlet.can_continue() else "NEUE KAMPAGNE"
	if PhoenixCampaign.active(game):
		caption = "NEUE KAMPAGNE" if PhoenixCampaign.checkpoint(game).is_empty() else "NÄCHSTER KAMPF"
	next_button = Kit.button(_canvas, caption + "   »", Rect2(1170, 818, 390, 62), 24, "gold")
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
	var peek := Kit.button(_canvas, "BRETT ANSEHEN", Rect2(40, 818, 230, 62), 18, "flat")
	peek.tooltip_text = "Auswertung ausblenden, solange die Maustaste gedrückt ist"
	peek.button_down.connect(func() -> void: modulate.a = 0.08)
	peek.button_up.connect(func() -> void: modulate.a = 1.0)
	for b: Control in [peek, menu, next_button]:
		Kit.appear(b, 1.0)
	next_button.grab_focus.call_deferred()


func _sound(key: String, delay: float) -> void:
	if _session == null:
		return
	if delay <= 0.0:
		_session.sound(key)
		return
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if is_instance_valid(_session):
			_session.sound(key))
