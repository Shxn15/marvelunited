class_name BotSwitch
extends Control
## WIP "Bot spielt mit" (WipSettings.BOT_PLAYER): who plays. The tab "BOT" at the handle of the
## hero decks gives all heroes to the bot or takes them back. With the pointer at the decks each of
## them has a switch of its own, for a partner that the bot plays; that one then stays on show. While
## the bot has the next decision, "SELBST SPIELEN" stands where a player ends the turn. Only
## GameState.bot_heroes changes here; BotDriver does the playing.

signal switched

const TAB := Vector2(DeckTray.TAB, 42)
const PILL := Vector2(60, 23)
const TAKE_OVER := Vector2(185, 47)
const ABOUT := "Der Bot spielt alle Helden, du schaust zu.\nSchalte ihn aus, und du machst genau dort weiter.\nNur ein Held: auf sein Deck zeigen.\nSpielt er meistens allein, zählt die Partie nicht für die Karriere."

var _game: GameController
var _tray: DeckTray
## The column with the buttons that end the turn.
var _ends: Control
var _all: Lamp
var _single: Array[Lamp] = []
## The pointer is at the decks.
var _near := false
var _take_over := Button.new()


func build(game: GameController, tray: DeckTray, ends: Control) -> void:
	name = "BotSwitch"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game = game
	_tray = tray
	_ends = ends
	_all = Lamp.new("Bot", TAB, ABOUT)
	add_child(_all)
	_all.pressed.connect(func() -> void: give([] if _game.bot_plays_all() else range(_game.heroes.size())))
	# The heroes of a solo match share one hand.
	for hero: HeroState in [] if game.solo_mode() else game.heroes:
		var pill := Lamp.new("Bot%d" % hero.index, PILL, "")
		pill.modulate.a = 0.0
		add_child(pill)
		pill.pressed.connect(_toggle.bind(hero.index))
		_single.append(pill)
	_take_over.name = "TakeOver"
	_take_over.text = "SELBST SPIELEN"
	_take_over.size = TAKE_OVER
	_take_over.focus_mode = Control.FOCUS_NONE
	_take_over.tooltip_text = "Der Bot hört auf, und du machst genau hier weiter."
	restyle()
	TapFeel.give(_take_over, Vector2(-9, 0), 1.35)
	_take_over.pressed.connect(take_over)
	add_child(_take_over)
	_process(0.0)


func restyle() -> void:
	if WipSettings.enabled(WipSettings.GLASS_HUD):
		GlassKey.dress(_take_over, 21)
	else:
		HudSkin.button(_take_over, "btn_paper", 17, HudSkin.INK)


## Not while others play at their own screens (online match).
func offered() -> bool:
	return WipSettings.enabled(WipSettings.BOT_PLAYER) and not _game.spectator and not _game.tutorial_mode() and not _game.game_over \
		and _game.away_heroes.is_empty() and _game.away_questions.is_empty()


## From now on the bot plays exactly these heroes.
func give(heroes: Array) -> void:
	heroes.sort()
	if heroes == _game.bot_heroes:
		return
	_game.bot_heroes = heroes
	switched.emit()


func _toggle(index: int) -> void:
	var heroes := _game.bot_heroes.duplicate()
	if index in heroes:
		heroes.erase(index)
	else:
		heroes.append(index)
	give(heroes)


## The hero whose decision it is comes back to the player; if the bot plays everybody, all do.
func take_over() -> void:
	var hero := _game.decider()
	if hero == null or _game.bot_plays_all():
		give([])
	else:
		_toggle(hero.index)


## A click on something the bot decides: this is the button for that.
func nudge() -> void:
	if _take_over.visible:
		TapFeel.arrive(_take_over, Vector2(-14, 0), 1.08, 0.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_near = Rect2(Vector2.ZERO, _tray.size).grow(8).has_point((make_input_local(event) as InputEventMouseMotion).position)


func _process(delta: float) -> void:
	# Phones have a key of their own for it.
	visible = offered() and _ends.visible
	if not visible:
		return
	# Above the handle, beside it while the decks are put away.
	var handle := _tray.toggle.position
	_all.position = (handle + Vector2(0, -TAB.y - 5)).lerp(handle + Vector2(-TAB.x - 5, _tray.toggle.size.y - TAB.y), 1.0 - _tray._openness)
	var everybody := _game.bot_plays_all()
	_all.set_state(everybody, not _game.bot_heroes.is_empty())
	for i in _single.size():
		var pill := _single[i]
		var on: bool = _game.heroes[i].index in _game.bot_heroes
		pill.position = _tray.slots[i].position + Vector2((DeckTray.CARD.x - PILL.x) * 0.5, -5)
		# With everybody on, the tab beside them says it all.
		pill.modulate.a = move_toward(pill.modulate.a, 1.0 if _near or (on and not everybody) else 0.0, delta * 8.0)
		pill.visible = pill.modulate.a > 0.0 and _tray.slots[i].visible and not _game.heroes[i].eliminated
		pill.set_state(on, on)
		pill.tooltip_text = "%s spielt der Bot." % _game.heroes[i].name if on else "%s dem Bot geben" % _game.heroes[i].name
	_take_over.visible = _game.bot_decides()
	_take_over.global_position = _ends.global_position + Vector2(0, _ends.size.y - TAKE_OVER.y)


## A small switch in the style of the handle of the decks, with the lamp of the settings.
class Lamp extends Button:
	var on := false
	## Some of what it stands for is on.
	var partly := false

	func _init(p_name: String, p_size: Vector2, about: String) -> void:
		name = p_name
		size = p_size
		flat = true
		focus_mode = Control.FOCUS_NONE
		tooltip_text = about
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		TapFeel.give(self, Vector2(0, -2))

	func set_state(p_on: bool, p_partly: bool) -> void:
		if on != p_on or partly != p_partly:
			on = p_on
			partly = p_partly
			queue_redraw()

	func _make_custom_tooltip(for_text: String) -> Object:
		return TableStyle.readable_tooltip(for_text)

	func _draw() -> void:
		var tint := TableStyle.GOLD if on or partly or is_hovered() else DeckTray.TRIM
		DeckTray.draw_plate(self, Rect2(Vector2.ZERO, size), tint)
		var upright := size.y > size.x * 0.8
		var fs := 15
		var face := HudSkin.heading
		var words := face.get_string_size("BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var lamp := Rect2(Vector2.ZERO, Vector2.ONE * 15)
		var base := (face.get_ascent(fs) - face.get_descent(fs)) * 0.5
		if upright:
			lamp.position = Vector2((size.x - lamp.size.x) * 0.5, size.y - lamp.size.y - 5)
			draw_string(face, Vector2((size.x - words.x) * 0.5, 13 + base), "BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)
		else:
			var left := (size.x - lamp.size.x - 4 - words.x) * 0.5
			lamp.position = Vector2(left, (size.y - lamp.size.y) * 0.5)
			draw_string(face, Vector2(lamp.end.x + 4, size.y * 0.5 + base), "BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)
		draw_texture_rect(HudSkin.art("radio_on_normal" if on else "radio_off_normal"), lamp, false)
