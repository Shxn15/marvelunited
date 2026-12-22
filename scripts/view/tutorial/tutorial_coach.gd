extends Control
## Interactive tutorial (data/tutorial.json): a guided match against Ultron.
## Each step first stages its situation with training commands (so the match
## jumps straight to the part being explained), then waits for the explained
## action or for WEITER. A gold frame marks the HUD part the step talks about.
## The coach never changes rules itself: it only issues training commands.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const PATH := "res://data/tutorial.json"
const PANEL := Vector2(600, 0)

signal finished

var hud: Node
var game: GameController
var steps: Array = []
var index := -1
## Training commands still to issue for the current step (one per idle frame).
var _pending: Array = []
var _journal_mark := 0
var _done := false
var _advance_at := -1.0
## Game time (scaled like the animations), for the pause after an explained action.
var _clock := 0.0
var _panel: Panel
var _counter: Label
var _title: Label
var _text: Label
var _next: Button
var _skip: Button
var _frame: Frame


static func load_steps() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return data.get("steps", []) if data is Dictionary else []


func setup(p_hud: Node) -> void:
	hud = p_hud
	game = hud.game
	name = "TutorialCoach"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	steps = load_steps()
	_frame = Frame.new()
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = Kit.box(self, Rect2(0, 0, PANEL.x, 200), Color("#081a33f2"), Color(Kit.GOLD, 0.8), 14)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_counter = Kit.label(_panel, "", Rect2(22, 14, 300, 22), 15, Kit.GOLD)
	_title = Kit.label(_panel, "", Rect2(22, 34, PANEL.x - 44, 40), 32, Kit.WHITE, Kit.Draft.title)
	_text = Kit.body(_panel, "", Rect2(24, 78, PANEL.x - 48, 60), 16, Kit.WHITE)
	_next = Kit.button(_panel, "WEITER", Rect2(PANEL.x - 182, 0, 160, 46), 18, "gold")
	_next.name = "Next"
	_next.pressed.connect(advance)
	_skip = Kit.button(_panel, "ÜBERSPRINGEN", Rect2(PANEL.x - 360, 0, 168, 46), 16, "flat")
	_skip.name = "Skip"
	_skip.tooltip_text = "Diesen Schritt auslassen und zum nächsten springen"
	_skip.pressed.connect(advance)
	var leave := Kit.button(_panel, "BEENDEN", Rect2(22, 0, 130, 46), 16, "flat")
	leave.name = "Leave"
	leave.tooltip_text = "Tutorial verlassen und zurück zum Hauptmenü"
	leave.pressed.connect(func() -> void: hud.menu_requested.emit())
	game.changed.connect(_on_changed)
	advance()


## Next step: stage it, then wait for its action.
func advance() -> void:
	if _done:
		return
	_advance_at = -1.0
	index += 1
	if index >= steps.size():
		_finish()
		return
	var step: Dictionary = steps[index]
	_pending = []
	for command: Dictionary in step.get("stage", []):
		var repeat := maxi(1, int(command.get("delta", 1))) if command.get("kind") == "mission" else 1
		for i in repeat:
			var single := command.duplicate()
			if repeat > 1:
				single.delta = 1
			_pending.append(single)
	if step.has("ensure"):
		_pending.append({"kind": "_ensure", "ensure": step.ensure})
	_show(step)
	_pump()


func _show(step: Dictionary) -> void:
	_counter.text = "TUTORIAL · SCHRITT %d / %d" % [index + 1, steps.size()]
	_title.text = str(step.get("title", ""))
	_text.text = str(step.get("text", ""))
	_text.size.y = 0
	var height: float = _text.get_combined_minimum_size().y
	var wait := str(step.get("wait", "next"))
	_next.visible = wait == "next"
	_skip.visible = wait != "next"
	var y := 78.0 + maxf(height, 22.0) + 16.0
	for b: Control in [_next, _skip, _panel.get_node("Leave")]:
		b.position.y = y
	_panel.size = Vector2(PANEL.x, y + 62)
	_panel.position = Vector2((size.x - PANEL.x) * 0.5, 150)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.modulate.a = 0.0
	_panel.scale = Vector2.ONE * 0.96
	var t := _panel.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "modulate:a", 1.0, 0.18)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.24)
	_frame.target = _focus(str(step.get("focus", "")))


## The HUD part a step talks about, or null.
func _focus(key: String) -> Control:
	match key:
		"storyline": return hud.story_bar
		"villain": return hud.story_bar.portrait
		"hand": return hud.hand_view
		"dock": return hud.dock
		"end": return hud._end_actions
	return null


func _process(delta: float) -> void:
	_clock += delta
	_pump()
	# WEITER waits until the staged part (e.g. Ultron's turn) has played out.
	_next.disabled = _busy() or not _pending.is_empty()
	if _advance_at >= 0.0 and _clock >= _advance_at and not _busy():
		advance()


## The match decides or still shows something: also what runs along with it (ActionFlow),
## because staging the next part would end that at once.
func _busy() -> bool:
	return game.is_busy() or game.flow_open


## Issues the staged commands one by one while the match is idle.
func _pump() -> void:
	while not _pending.is_empty() and not _busy() and not game.game_over:
		var command: Dictionary = _pending.pop_front()
		if command.kind == "_ensure":
			_ensure(command.ensure)
		else:
			game.training_command(_resolve(command))
	if _pending.is_empty() and _advance_at < 0.0:
		_journal_mark = game.journal.size()


## "hero" / "hero1" locations mean the active hero's (or hero 1's) current location.
func _resolve(command: Dictionary) -> Dictionary:
	var c := command.duplicate()
	var place := str(c.get("location", ""))
	if place == "hero":
		c.location = game.active_hero().location
	elif place.begins_with("hero"):
		c.location = game.heroes[int(place.trim_prefix("hero"))].location
	return c


## Plays the given card when the active hero cannot use `symbol` right now.
func _ensure(rule: Dictionary) -> void:
	var hero := int(rule.get("hero", 0))
	var ready := game.phase == GameController.Phase.HERO_ACTIONS and game.current_hero == hero \
		and game.remaining(str(rule.get("symbol", ""))) > 0
	if not ready:
		game.training_command({"kind": "card", "hero": hero, "card": int(rule.get("card", 0))})


func _on_changed() -> void:
	if _done or index < 0 or index >= steps.size() or not _pending.is_empty():
		return
	if game.game_over:
		if game.won:
			_finish()
		return
	if _advance_at >= 0.0 or not _reached(str(steps[index].get("wait", "next"))):
		return
	# Let the animation of the action play before the next part starts.
	_advance_at = _clock + 0.7


## The step's action was performed since the step was staged.
func _reached(wait: String) -> bool:
	if wait == "next" or wait == "win":
		return false
	for i in range(_journal_mark, game.journal.size()):
		var entry: Dictionary = game.journal[i]
		if entry.has("action") and str(entry.action.get("kind", "")) == wait:
			return true
	return false


func _finish() -> void:
	if _done:
		return
	_done = true
	_frame.target = null
	_panel.hide()
	finished.emit()


## A pulsing gold frame around the focused control; clicks pass through.
class Frame extends Control:
	var target: Control:
		set(value):
			target = value
			queue_redraw()
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		if target != null:
			queue_redraw()

	func _draw() -> void:
		if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
			return
		var bounds := _bounds(target)
		if bounds.size.x < 4.0 or bounds.size.y < 4.0:
			return
		var r := bounds.grow(8.0 + 3.0 * sin(_t * 4.0))
		r.position -= get_global_rect().position
		var c := Color(Kit.GOLD, 0.75 + 0.25 * sin(_t * 4.0))
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.border_color = c
		style.set_border_width_all(4)
		style.set_corner_radius_all(12)
		style.shadow_color = Color(Kit.GOLD, 0.35)
		style.shadow_size = 14
		draw_style_box(style, r)

	## The visible area of a control: its own rect, or the union of the visible
	## children that carry the content (the hand and the action dock are wide
	## anchors around a few cards and rows).
	func _bounds(node: Control) -> Rect2:
		var union := Rect2()
		for child in node.find_children("*", "Control", true, false):
			var c := child as Control
			if not c.is_visible_in_tree() or c.size.x < 8.0 or c.size.y < 8.0 or c.get_child_count() == 0 and c is Container:
				continue
			if c.get_parent() != node and c.get_parent().get_parent() != node:
				continue
			var r := c.get_global_rect()
			union = r if union.size == Vector2.ZERO else union.merge(r)
		var own := node.get_global_rect()
		if union.size == Vector2.ZERO or (own.size.y >= 24.0 and own.size.x < get_viewport_rect().size.x * 0.8):
			return own
		return union
