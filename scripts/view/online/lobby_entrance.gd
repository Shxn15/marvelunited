class_name LobbyEntrance
extends Control
## The way into an online lobby: open one, or type in the code of a friend. A code that was copied
## in a chat is there by itself. Below one's own figure is the name the others read.

signal create_wanted
signal join_wanted(code: String)
signal cancel_wanted

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const OPEN := Rect2(590, 142, 450, 560)
const JOIN := Rect2(1082, 142, 450, 560)
const CODE := Rect2(1112, 483, 390, 74)
const ART := "res://assets/textures/locations/%s.webp"
## The part of a location card that shows only its picture.
const PART := Vector4(0.06, 0.262, 0.88, 0.46)
const HEAD := 236.0
const NAME_PLATE := Vector2(360, 74)
const PASTED := "AUS DER ZWISCHENABLAGE ÜBERNOMMEN"
const KNOWN := "ZULETZT BENUTZT"
const HOW := "EINFÜGEN ODER ABTIPPEN"

## Codes of lobbies opened here: one of them in the clipboard leads nowhere.
static var _own_codes: Array = []

var player_name: LineEdit
var code: LineEdit
var create: LobbyButton
var join: LobbyButton
var cancel: Button
var plate := Control.new()
var _note: Label
## Below the code: why it did not work.
var _trouble: RichTextLabel
## Where the code came from (PASTED, KNOWN), "" once it was typed.
var _source := ""
var _busy := false
var _progress := ""
var _problem := ""


func _init() -> void:
	name = "Entrance"
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build_open()
	_build_join()
	_build_name()
	LobbyKit.centered(self, "KEINE ANMELDUNG  ·  NIEMAND FREMDES  ·  2 BIS 4 SPIELER", 1061, 728, 17, Kit.SOFT, 2)
	var last := OnlineProfile.last_place()
	if not InviteCode.read(last.code).is_empty():
		put_code(last.code, KNOWN)
	look_at_clipboard()
	_look()


func _window(box: Rect2, picture: String, title: String, text: String) -> void:
	var glass := Kit.Backing.new(Vector4.ZERO, load(ART % picture), HEAD)
	add_child(glass)
	glass.position = box.position
	glass.size = box.size
	(glass._glass.material as ShaderMaterial).set_shader_parameter("crop", PART)
	Kit.shade(Kit.lettering(self, title, box.position + Vector2(30, 168), 44, Kit.PAPER, 0, 390.0))
	Kit.body(self, text, 390.0, 18, Color("#dcefff")).position = box.position + Vector2(31, 244)


func _build_open() -> void:
	_window(OPEN, "helicarrier", "PARTIE ERSTELLEN", "Du bekommst einen Code und schickst ihn deinen Freunden. Jeder wählt seinen Helden, du bestimmst den Gegner.")
	for i in LobbyRoom.PLACES:
		var middle := OPEN.position + Vector2(70 + i * 103, 396)
		LobbyKit.pane(self, Rect2(middle - Vector2(40, 38), Vector2(80, 70)), LobbyKit.GOLD if i == 0 else LobbyKit.SKY, {"corner": 10.0, "reach": 12.0, "solid": 0.6})
		if i == 0:
			LobbyKit.centered(self, "DU", middle.x, middle.y - 21, 26, LobbyKit.GOLD)
		else:
			LobbyKit.centered(self, "+", middle.x, middle.y - 32, 40, Color("#9fdcf5"))
	create = LobbyButton.new(self, Rect2(OPEN.position.x + 30, OPEN.end.y - 92, 390, 62), 30)
	create.name = "Create"
	create.pressed.connect(func() -> void: create_wanted.emit())


func _build_join() -> void:
	_window(JOIN, "x_jet", "MITSPIELEN", "Ein Freund hat dir einen Code geschickt? Kopier ihn, dann steht er hier von allein drin.")
	LobbyKit.pane(self, CODE, LobbyKit.SKY, {"corner": 12.0, "reach": 26.0, "body": Color(0.010, 0.030, 0.062), "solid": 0.92})
	code = LobbyKit.field(self, "CODE …", Rect2(CODE.position + Vector2(8, 4), Vector2(CODE.size.x - 16, 46)), 33, 2)
	code.name = "Code"
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "focus", "read_only"]:
		code.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	code.text_changed.connect(func(_text: String) -> void:
		_source = ""
		_problem = ""
		_look())
	code.text_submitted.connect(func(_text: String) -> void: _join())
	_note = Kit.lettering(self, "", Vector2.ZERO, 13, LobbyKit.GREEN, 1)
	_note.name = "Note"
	_trouble = Kit.body(self, "", 390.0, 14, LobbyKit.CORAL.lightened(0.25))
	_trouble.name = "Trouble"
	_trouble.position = Vector2(CODE.position.x + 1, CODE.end.y + 1)
	join = LobbyButton.new(self, Rect2(JOIN.position.x + 30, JOIN.end.y - 92, 390, 62), 30)
	join.name = "Join"
	join.pressed.connect(_join)
	cancel = LobbyKit.key(self, "ABBRECHEN", Rect2(CODE.end.x - 112, CODE.end.y + 12, 112, 30), 14)
	cancel.name = "Cancel"
	cancel.pressed.connect(func() -> void: cancel_wanted.emit())


## The lobby puts it at the foot of the figure.
func _build_name() -> void:
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = NAME_PLATE
	add_child(plate)
	LobbyKit.pane(plate, Rect2(Vector2.ZERO, NAME_PLATE), LobbyKit.GOLD, {"solid": 0.90, "reach": 40.0})
	player_name = LobbyKit.field(plate, "DEIN NAME", Rect2(10, 3, 224, 40), 27)
	player_name.name = "PlayerName"
	player_name.max_length = LobbyRoom.NAME_LENGTH
	player_name.text = OnlineProfile.player_name()
	player_name.add_theme_color_override("font_color", LobbyKit.GOLD)
	for state: String in ["normal", "focus", "read_only"]:
		var clear := StyleBoxEmpty.new()
		clear.content_margin_left = 10
		player_name.add_theme_stylebox_override(state, clear)
	player_name.text_changed.connect(OnlineProfile.remember_name)
	player_name.text_submitted.connect(func(_text: String) -> void: player_name.release_focus())
	Kit.lettering(plate, "SO HEISST DU FÜR ANDERE", Vector2(21, 42), 17, Kit.PAPER, 1, 210.0)
	var change := LobbyKit.key(plate, "NAME ÄNDERN" if not player_name.text.is_empty() else "EINGEBEN", Rect2(NAME_PLATE.x - 130, 19, 116, 36))
	change.name = "Rename"
	change.pressed.connect(func() -> void:
		player_name.grab_focus()
		player_name.select_all())


func _join() -> void:
	if not InviteCode.read(code.text).is_empty() and not _busy:
		join_wanted.emit(code.text)


## Writes a code into the field. `source`: PASTED or KNOWN.
func put_code(text: String, source: String) -> void:
	code.text = text.strip_edges()
	_source = source
	_problem = ""
	_look()


## A code that was copied somewhere else goes into the field, unless somebody types there.
func look_at_clipboard() -> void:
	if code == null or code.has_focus() or _busy or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) or DisplayServer.get_name() == "headless":
		return
	var text := DisplayServer.clipboard_get().strip_edges()
	var found := InviteCode.read(text) if text.length() < 200 else {}
	if not found.is_empty() and InviteCode.plain(text) != InviteCode.plain(code.text) and InviteCode.plain(text) not in _own_codes:
		put_code(text, PASTED)


static func note_own(own: String) -> void:
	_own_codes.append(InviteCode.plain(own))


## `busy`: on the way into a lobby, and how far. `problem`: why it did not work the last time.
func update(busy: bool, problem: String, progress := "") -> void:
	_busy = busy
	_progress = progress
	_problem = problem
	_look()


func _look() -> void:
	if join == null:
		return
	var good := not InviteCode.read(code.text).is_empty()
	var fs := TableStyle.fit(code.text, Kit.Art._type(2), 33, 350.0)
	code.add_theme_font_size_override("font_size", fs)
	code.editable = not _busy
	create.say(LobbyButton.Look.OFF if _busy else LobbyButton.Look.GOLD, "LOBBY ÖFFNEN")
	join.say(LobbyButton.Look.GOLD if good and not _busy else LobbyButton.Look.OFF, "VERBINDE …" if _busy else "BEITRETEN")
	cancel.visible = _busy
	_trouble.text = _problem
	_note.text = _progress if _busy else _source if not _source.is_empty() else "CODE ERKANNT" if good else HOW
	_note.add_theme_color_override("font_color", LobbyKit.GREEN if good else Kit.MUTED)
	_note.reset_size()
	_note.position = Vector2(CODE.get_center().x - _note.size.x * 0.5, CODE.position.y + 51)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and is_visible_in_tree():
		look_at_clipboard()
