class_name LobbyPlan
extends Control
## What is going to be played, on both sides of the opponent's projection in the online lobby. The
## host changes it here, the guests read it (LobbyConnection.plan).

signal foe_wanted
signal rules_wanted
signal places_wanted

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Rules := preload("res://scripts/core/match_challenges.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const FOE := Vector2(92, 116)
const BOARD := Rect2(1124, 116, 384, 222)
## Size of the letters and width of the rules of an opponent, from the best to the narrowest, and
## how high they may be: below them stand the figures.
const RULES := [[16, 340.0], [16, 440.0], [15, 470.0], [14, 470.0]]
const RULES_HIGH := 78

var _stamp := ""


func _init() -> void:
	name = "Plan"
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The plan of the host, from the choices of the selection screen.
static func of(selection: Node) -> Dictionary:
	var db: ContentDB = selection._db
	var rules: Dictionary = db.scenario.get("challenges", {})
	var extra := int(int(rules.get("sentinel", 0)) > 0) + int(int(rules.get("takeover", 0)) in [6, 9])
	for key: String in ["plan_b", "endangered_locations", "secret_identity", "deadpool_chaos", "equipment"]:
		extra += int(bool(rules.get(key, false)))
	return {"villain": str(selection._villain), "difficulty": maxi(0, Rules.LEVELS.find(rules.get("difficulty", "standard"))), "rules": extra,
		"places": LocationPool.enabled_ids(db, selection._excluded_locations).size(), "all": LocationPool.enabled_ids(db, []).size()}


## `villain`: its data; that may be one the host only looks at. Then its rules stand in the list
## (`brief`), and nothing can be changed.
func show_plan(plan: Dictionary, villain: Dictionary, host: bool, brief: bool) -> void:
	host = host and not brief
	var stamp := str([plan, villain.get("id"), host, brief])
	if stamp == _stamp:
		return
	_stamp = stamp
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not villain.is_empty():
		_foe(villain, host, brief)
	if plan.size() < 5:
		return
	LobbyKit.pane(self, BOARD, LobbyKit.SKY, {"solid": 0.82})
	Kit.lettering(self, "DIE PARTIE", BOARD.position + Vector2(24, 10), 23)
	var level := str(Rules.TITLES[clampi(int(plan.difficulty), 0, Rules.TITLES.size() - 1)]).to_upper()
	var rules := "KEINE" if int(plan.rules) == 0 else "%d AKTIV" % int(plan.rules)
	var places := "ALLE %d" % int(plan.all) if plan.places == plan.all else "%d VON %d" % [int(plan.places), int(plan.all)]
	_row(0, "SCHWIERIGKEIT", level, host, rules_wanted)
	_row(1, "ZUSATZREGELN", rules, host, rules_wanted)
	_row(2, "ORTE", places, host, places_wanted)


func _foe(villain: Dictionary, host: bool, brief: bool) -> void:
	Kit.lettering(self, "GEGNER", FOE, 20, LobbyKit.CORAL, 4)
	Kit.shade(Kit.lettering(self, str(villain.name).to_upper(), FOE + Vector2(-3, 18), 80, Kit.PAPER, 0, 470.0))
	if brief:
		return
	var body: RichTextLabel
	for way: Array in RULES:
		if body != null:
			body.free()
		body = Kit.body(self, str(villain.get("description", "")), way[1], way[0], Color("#ffd9d6"))
		if body.get_content_height() <= RULES_HIGH:
			break
	body.position = FOE + Vector2(3, 120)
	if host:
		var change := LobbyKit.key(self, "GEGNER ÄNDERN", Rect2(FOE + Vector2(2, 128 + body.get_content_height()), Vector2(158, 38)), 17)
		change.name = "ChangeFoe"
		change.pressed.connect(func() -> void: foe_wanted.emit())


func _row(index: int, title: String, value: String, host: bool, wanted: Signal) -> void:
	var rect := Rect2(BOARD.position + Vector2(18, 50 + index * 54), Vector2(348, 48))
	var strip := Kit.strip(self, rect, [Color("#10304e"), Color("#4fb4e6")])
	Kit.lettering(self, title, rect.position + Vector2(18, 15), 15, Kit.SOFT, 1)
	Kit.lettering(self, value, rect.position + Vector2(160, 10), 21, Kit.PAPER, 0, 146.0)
	if not host:
		return
	HudSkin.picture(self, LobbyKit.FORWARD, Rect2(rect.position + Vector2(316, 16), Vector2(16, 16))).modulate = Color("#8fd9f7")
	var button := Button.new()
	button.name = "Row%d" % index
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.mouse_entered.connect(func() -> void: strip.modulate = Color(1.5, 1.4, 1.25))
	button.mouse_exited.connect(func() -> void: strip.modulate = Color.WHITE)
	button.pressed.connect(func() -> void: wanted.emit())
