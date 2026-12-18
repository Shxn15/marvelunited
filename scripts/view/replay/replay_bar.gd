extends Control
## Replay viewer: plays a recorded match (MatchHistory row "replay") step by step
## on the real table. The match is locked for players (GameState.spectator); this
## bar applies the journal entries with GameController.replay_entry(). Stepping back
## reloads the scene and rebuilds the match up to the earlier step, like a resumed
## save. Nothing is recorded, saved or counted while watching.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const SPEEDS := [1.0, 2.0, 4.0]
const INTERVAL := 1.1

var game: GameController
var hud: Node
var session: ReleaseSessionService
## The whole recorded journal and the index of the next entry to play.
var journal: Array = []
var step_index := 0
var playing := false
var speed_index := 0
var _wait := 0.0
var _box: Panel
var _counter: Label
var _play: Button
var _speed: Button


## The part of a recording that is rebuilt instantly before watching resumes.
static func start_point(watch: Dictionary) -> Dictionary:
	var full: Array = watch.get("journal", [])
	var at := clampi(int(watch.get("position", 0)), 0, full.size())
	return {"seed": int(watch.get("seed", 0)), "scenario": (watch.get("scenario", {}) as Dictionary).duplicate(true),
		"journal": full.slice(0, at)}


static func attach(p_hud: Node, p_game: GameController, p_session: ReleaseSessionService) -> Control:
	var bar := new()
	bar.hud = p_hud
	bar.game = p_game
	bar.session = p_session
	bar.journal = p_session.watch.get("journal", [])
	bar.step_index = clampi(int(p_session.watch.get("position", 0)), 0, bar.journal.size())
	bar.playing = bool(p_session.watch.get("playing", false))
	bar.speed_index = int(p_session.watch.get("speed", 0))
	p_game.spectator = true
	p_game.undo_enabled = false
	p_hud.add_child(bar)
	bar._build()
	return bar


func _build() -> void:
	name = "ReplayBar"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = TableStyle.theme()
	_box = Kit.box(self, Rect2(0, 0, 880, 76), Color("#081a33f2"), Color(Kit.GOLD, 0.8), 14)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	Kit.label(_box, "WIEDERGABE", Rect2(18, 8, 200, 30), 24, Kit.GOLD, Kit.Draft.title)
	_counter = Kit.label(_box, "", Rect2(18, 40, 200, 26), 15, Kit.PALE)
	var buttons := [["ANFANG", _restart, 104], ["ZURÜCK", step_back, 104], ["", _toggle, 112], ["WEITER", step, 104], ["", _cycle_speed, 64], ["BEENDEN", leave, 118]]
	var x := 210.0
	for i in buttons.size():
		var entry: Array = buttons[i]
		var b := Kit.button(_box, entry[0], Rect2(x, 14, entry[2], 48), 16, "gold" if i == 2 else "flat")
		b.pressed.connect(entry[1])
		x += entry[2] + 6
		if i == 2:
			_play = b
		elif i == 4:
			_speed = b
	_play.name = "Play"
	_refresh()
	resized.connect(_place)
	_place()


func _place() -> void:
	_box.position = Vector2((size.x - _box.size.x) * 0.5, 100)


func _refresh() -> void:
	_counter.text = "Schritt %d / %d%s" % [step_index, journal.size(), "  ·  Ende" if step_index >= journal.size() else ""]
	_play.text = "PAUSE" if playing else "ABSPIELEN"
	_speed.text = "%d×" % int(SPEEDS[speed_index])


## The match is ready for the next entry: no animation running, and either a
## question waits for its recorded answer or nothing is left in the queue.
func can_step() -> bool:
	return step_index < journal.size() and not game.waiting and not game.game_over \
		and (not game.pending.is_empty() or game._queue.is_empty())


## Plays the next recorded entry. Single-option questions of the live table
## (they are not journaled) are answered on the way.
func step() -> void:
	if not can_step():
		return
	var entry: Dictionary = journal[step_index]
	if not game.pending.is_empty() and game.pending.options.size() == 1 and not entry.has("choice"):
		game.replay_entry({"choice": 0})
		return
	hud.banner.finish()
	game.replay_entry(entry)
	step_index += 1
	_refresh()


func _process(delta: float) -> void:
	if not playing:
		return
	if step_index >= journal.size():
		playing = false
		_refresh()
		return
	_wait -= delta * float(SPEEDS[speed_index])
	if _wait <= 0.0 and can_step():
		_wait = INTERVAL
		step()


func _toggle() -> void:
	playing = not playing
	_wait = 0.0
	_refresh()


func _cycle_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()
	_refresh()


## Back one entry: the table is rebuilt up to there.
func step_back() -> void:
	_reload(maxi(0, step_index - 1))


func _restart() -> void:
	_reload(0)


func _reload(at: int) -> void:
	session.watch["position"] = at
	session.watch["playing"] = false
	session.watch["speed"] = speed_index
	get_tree().reload_current_scene()


func leave() -> void:
	session.watch = {}
	get_tree().reload_current_scene()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_RIGHT: step()
		KEY_LEFT: step_back()
		KEY_P: _toggle()
		_: return
	get_viewport().set_input_as_handled()
