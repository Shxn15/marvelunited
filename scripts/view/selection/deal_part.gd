class_name DealPart
extends Control
## The page before a Super Villain match: on the left what the heroes get, on the right the villain's
## four cards of which he keeps three, and where he starts. Both sides sit at the same screen, so the
## cards of either lie face down until somebody turns them over. The choices are in VillainDeal.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const AID := Rect2(40, 556, 600, 268)
const FOE := Rect2(690, 112, 870, 588)
const CARD := Vector2(196, 273)
## A Super Hero card in a team of four, and in a smaller one.
const SMALLEST := Vector2(64, 89)
const SMALL := Vector2(78, 108)
const DEEP := Color("#1d0810")

var deal: VillainDeal
var _selection: Node
var _screen: Control
## Whether the cards of the heroes, or those of the villain, lie open.
var _aid_open := false
var _foe_open := false
## The Super Hero card that waits for another one to change places with.
var _marked := ""
var _small := SMALL


func setup(screen: Control, selection: Node) -> void:
	name = "DealPart"
	mouse_filter = MOUSE_FILTER_IGNORE
	_screen = screen
	_selection = selection
	deal = selection.dealing
	deal.changed.connect(func() -> void:
		if is_visible_in_tree():
			refresh())


## As HelperPart.SPOTS, for the heroes of this match.
func spot(index: int) -> Vector3:
	var many := deal.heroes.size()
	if index >= many:
		return Vector3.ZERO
	return Vector3((AID.position.x + AID.size.x * (index + 0.5) / many) / 1600.0, 0.34 if many < 4 else 0.30, 0.535)


func open() -> void:
	_aid_open = false
	_foe_open = false
	_marked = ""


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	Glyph.key(self, "back", Rect2(28, 28, 50, 46), "Zurück (Esc)").pressed.connect(func() -> void: _screen.step_back())
	var title := Kit.lettering(self, "SUPER VILLAIN", Vector2(98, 22), 42)
	Kit.lettering(self, "EINER VON EUCH SPIELT DEN SCHURKEN", Vector2(116 + title.size.x, 36), 20, LobbyKit.CORAL, 1)
	_show_leader()
	_show_team()
	_show_aid()
	_show_foe()
	var go := GoButton.new(Rect2(1196, 716, 364, 108))
	go.name = "Play"
	add_child(go)
	go.say("LÄDT …" if _selection._launching else "SPIELEN" if deal.ready() else "KARTEN WÄHLEN", deal.ready() and _selection.can_launch())
	go.pressed.connect(func() -> void: _selection._launch(true))


func _foe() -> Dictionary:
	return _selection._db.villains[deal.villain]


## At the top right who the villain is and at which device he sits.
func _show_leader() -> void:
	var face := TableStyle.portrait(deal.villain)
	var frame := Vector2(84, 84)
	var pane := LobbyKit.pane(self, Rect2(Vector2(1476, 14), frame), LobbyKit.CORAL, {"solid": 1.0, "corner": 11.0, "reach": 20.0})
	pane.show_art(face, VillainFaces.place(deal.villain, face, frame * 0.5, frame))
	var words := str(_foe().name).to_upper()
	var label := Kit.lettering(self, words, Vector2(0, 16), 42, LobbyKit.CORAL.lightened(0.35), 0, 440.0)
	label.position.x = 1458 - label.size.x
	if deal.has_phones():
		var key := LobbyKit.key(self, "SPIELT AM PC" if deal.leader == VillainDeal.PC else "SPIELT AN " + deal.leader_name(), Rect2(1254, 66, 204, 34), 17, null, LobbyKit.CORAL)
		key.name = "Leader"
		key.tooltip_text = "Anderes Gerät für den Schurken"
		key.pressed.connect(deal.next_leader)


func _show_team() -> void:
	for i in deal.heroes.size():
		var x := spot(i).x * 1600.0
		Kit.shade(LobbyKit.centered(self, str(_selection._db.heroes[deal.heroes[i]].name).to_upper(), x, 496, 25, Kit.PAPER, 0, AID.size.x / deal.heroes.size() - 14.0))


# ---------------------------------------------------------------- what the heroes get

func _show_aid() -> void:
	LobbyKit.pane(self, AID, LobbyKit.SKY, {"solid": 0.93})
	_small = SMALL if deal.heroes.size() < 4 else SMALLEST
	var share := SuperVillain.hero_share(deal.heroes.size())
	Kit.lettering(self, "STARTHILFE DER HELDEN", AID.position + Vector2(20, 12), 25)
	Kit.lettering(self, ("VERTEILT DIE MARKER, " if deal.heroes.size() > 1 else "") + ("JEDER BEKOMMT 1 HELDENKARTE" if share == 1 else "DU BEKOMMST %d HELDENKARTEN" % share), AID.position + Vector2(20, 46), 17, LobbyKit.SKY, 1, 400.0)
	var turn := LobbyKit.key(self, "VERDECKEN" if _aid_open else "KARTEN ZEIGEN", Rect2(AID.end.x - 176, AID.position.y + 16, 156, 38), 17)
	turn.name = "TurnAid"
	turn.tooltip_text = "Der Schurke schaut dabei weg"
	turn.pressed.connect(func() -> void:
		_aid_open = not _aid_open
		_marked = ""
		refresh())
	var columns: int = deal.heroes.size()
	var wide := (AID.size.x - 16.0 - (106.0 if columns < 4 else 0.0)) / columns
	var y := AID.position.y + 88.0
	for i in columns:
		var id: String = deal.heroes[i]
		var own: Array = deal.hero_cards[id]
		var x := AID.position.x + 14.0 + i * wide
		for k in own.size():
			_hero_card(own[k], id, Vector2(x + k * (_small.x + 6), y))
		_tokens(id, Vector2(x + own.size() * (_small.x + 6) + 2.0, y), wide - own.size() * (_small.x + 6) - 8.0)
	if columns < 4:
		for card: String in deal.spare:
			_hero_card(card, "", Vector2(AID.end.x - _small.x - 20, y))
		LobbyKit.centered(self, "ÜBRIG", AID.end.x - 20 - _small.x * 0.5, y + _small.y + 4, 15, Kit.SOFT, 1)
	var hint := "MARKER ANTIPPEN GIBT SIE WEITER" if columns > 1 else ""
	if _aid_open:
		hint = ("NOCH EINE KARTE ANTIPPEN TAUSCHT SIE" if not _marked.is_empty() else "ZWEI KARTEN ANTIPPEN TAUSCHT SIE") + ("  ·  MARKER GEHEN WEITER" if columns > 1 else "")
	Kit.lettering(self, hint, Vector2(AID.position.x + 20, AID.end.y - 36), 15, LobbyKit.GOLD if not _marked.is_empty() else Kit.SOFT, 1, 480.0)


func _hero_card(id: String, hero: String, at: Vector2) -> void:
	if not _aid_open:
		var back := Control.new()
		back.position = at
		back.size = _small
		back.mouse_filter = MOUSE_FILTER_IGNORE
		var data: Dictionary = _selection._db.heroes.get(hero, {})
		# Kept by the function: a picture nobody holds is gone before it is drawn.
		var face: Texture2D = TableStyle.hud_portrait(hero) if not hero.is_empty() else null
		back.draw.connect(func() -> void: DeckTray.draw_back(back, Rect2(Vector2.ZERO, _small), face, Color(str(data.get("color", "#4d6f8c"))), " "))
		add_child(back)
		return
	var button := PickCard.make(self, id, load(SuperVillain.card(id).art), Rect2(at, _small), id == _marked, true)
	button.pivot_offset = Vector2(_small.x * (0.5 if at.x > 150.0 else 0.0), _small.y)
	PickCard.grow(button, 3.3)
	button.pressed.connect(func() -> void:
		var other := _marked
		_marked = id if other.is_empty() else ""
		_selection._sound()
		if other.is_empty() or other == id:
			refresh()
		else:
			deal.swap(other, id))


func _tokens(hero: String, at: Vector2, room: float) -> void:
	var own: Array = []
	for symbol: String in Sym.ALL:
		for i in int(deal.tokens[hero].get(symbol, 0)):
			own.append(symbol)
	var dim := 44.0
	var across := maxi(1, floori((room + 4.0) / (dim + 4.0)))
	while dim > 18.0 and ceili(own.size() / float(across)) * (dim + 4.0) > _small.y + 6.0:
		dim -= 2.0
		across = maxi(1, floori((room + 4.0) / (dim + 4.0)))
	for i in own.size():
		var key := Button.new()
		key.name = "%s_%d" % [hero, i]
		key.focus_mode = FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		key.position = at + Vector2((i % across) * (dim + 4.0), floori(i / float(across)) * (dim + 4.0))
		key.size = Vector2.ONE * dim
		key.disabled = deal.heroes.size() < 2
		add_child(key)
		HudSkin.picture(key, HudSkin.art(own[i] + "_sticker"), Rect2(Vector2.ZERO, key.size)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not key.disabled:
			key.tooltip_text = "Weitergeben"
			key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			TapFeel.give(key, Vector2(0, -2))
		key.pressed.connect(func() -> void:
			_selection._sound("pawn_set")
			deal.pass_on(hero, own[i]))


# ---------------------------------------------------------------- the villain

func _show_foe() -> void:
	LobbyKit.pane(self, FOE, LobbyKit.CORAL, {"solid": 0.95, "body": DEEP})
	var x := FOE.position.x + 28.0
	var title := Kit.lettering(self, "DEINE SCHURKENKARTEN", Vector2(x, 124), 32)
	var at_phone := deal.leader != VillainDeal.PC
	Kit.lettering(self, "BEHALTE %d VON %d" % [SuperVillain.KEPT, SuperVillain.DEALT], Vector2(x + title.size.x + 20, 133), 20, LobbyKit.GOLD, 1)
	var opened := _foe_open and not at_phone
	for i in deal.dealt.size():
		var id: String = deal.dealt[i]
		var rect := Rect2(Vector2(x + i * (CARD.x + 10), 176), CARD)
		if opened:
			var on := id in deal.kept
			var button := PickCard.make(self, id, load(SuperVillain.card(id).art), rect, on, deal.kept.size() < SuperVillain.KEPT)
			button.tooltip_text = "%s %s" % [SuperVillain.card(id).trigger, SuperVillain.card(id).text]
			button.pressed.connect(func() -> void:
				_selection._sound()
				deal.toggle(id))
		else:
			HudSkin.picture(self, load(_foe().back), rect).modulate = Color(0.50, 0.46, 0.50)
	if opened:
		var done := LobbyKit.key(self, "VERDECKEN", Rect2(FOE.end.x - 176, 122, 148, 40), 18, null, LobbyKit.CORAL)
		done.name = "TurnFoe"
		done.pressed.connect(_turn_foe.bind(false))
	else:
		_show_veil(at_phone)
	Kit.body(self, "Pro Zug darfst du 1 davon ausspielen, wenn ihr Auslöser passt. Danach ist sie weg.", 810, 18).position = Vector2(x, 462)
	_show_start(x)


func _show_veil(at_phone: bool) -> void:
	var middle := FOE.get_center().x
	var state := "%d KARTEN BEHALTEN" % SuperVillain.KEPT if deal.ready() else "NUR DER SCHURKE SIEHT SEINE KARTEN"
	if at_phone:
		state = "%s HAT GEWÄHLT" % deal.leader_name() if deal.ready() else "%s WÄHLT SEINE KARTEN" % deal.leader_name()
	Kit.shade(LobbyKit.centered(self, state if at_phone or deal.ready() else "HELDEN, WEGSCHAUEN!", middle, 226, 46))
	if at_phone:
		return
	if not deal.ready():
		Kit.shade(LobbyKit.centered(self, state, middle, 284, 19, LobbyKit.CORAL.lightened(0.3), 1))
	var show_them := LobbyKit.key(self, "NOCH EINMAL ANSEHEN" if deal.ready() else "KARTEN ZEIGEN", Rect2(middle - 140, 330, 280, 58), 25, null, LobbyKit.CORAL)
	show_them.name = "TurnFoe"
	show_them.pressed.connect(_turn_foe.bind(true))


func _turn_foe(on: bool) -> void:
	_foe_open = on
	_selection._sound()
	refresh()


## Six places, one of them golden: that is where he begins. The heroes decide.
func _show_start(x: float) -> void:
	var title := Kit.lettering(self, "STARTORT", Vector2(x, 504), 25)
	var foe := str(_foe().name)
	Kit.lettering(self, ("DIE HELDEN BESTIMMEN, WO %s BEGINNT" if deal.start >= 0 else "%s BRINGT SEINEN STARTORT MIT") % foe.to_upper(), Vector2(x + title.size.x + 18, 510), 18, LobbyKit.GOLD, 1, 560.0)
	var wide := 130.0
	for i in deal.locations.size():
		var id: String = deal.locations[i]
		var rect := Rect2(x + i * (wide + 7.0), 548, wide, 92)
		var here := i == maxi(0, deal.start)
		var button := PickCard.make(self, "Start%d" % i, null, rect, here, deal.start >= 0)
		var picture: TextureRect = button.get_child(-1)
		var texture: Texture2D = _selection._previews.texture("location", id)
		picture.texture = _band(texture if texture != null else load(str(_selection._db.locations[id].texture)))
		picture.modulate = Color.WHITE if here else Color(0.62, 0.64, 0.70)
		var label := LobbyKit.centered(self, str(_selection._db.locations[id].name).to_upper(), rect.get_center().x, 646, 16, LobbyKit.GOLD if here else Kit.SOFT, 0, wide)
		if label.size.x > wide:
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.size.x = wide
			label.position.x = rect.position.x
		button.pressed.connect(func() -> void:
			_selection._sound("pawn_set")
			deal.start_at(i))


## The middle of a picture, as wide as the keys of the places.
static func _band(texture: Texture2D) -> Texture2D:
	var part := AtlasTexture.new()
	var dim := texture.get_size()
	part.atlas = texture
	part.region = Rect2(dim.x * 0.17, dim.y * 0.215, dim.x * 0.66, dim.x * 0.66 * 92.0 / 130.0)
	return part
