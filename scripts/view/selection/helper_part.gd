class_name HelperPart
extends Control
## The Commander mode in the selection: one hero large, four helpers behind with their three cards
## below. A click on the cards opens all that fit of this helper; the golden button leads to the
## Battle Plans first. The page before a Super Villain match (DealPart) opens here as well. Lies on the canvas of SelectionScreen (1600 x 900).

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
enum Page {TEAM, CARDS, PLANS, DEAL}
## As SelectionScreen.PLACES: the main hero and the helpers.
const SPOTS := [Vector3(0.128, 0.560, 0.752), Vector3(0.330, 0.285, 0.590), Vector3(0.445, 0.285, 0.580), Vector3(0.560, 0.285, 0.580), Vector3(0.675, 0.285, 0.590)]
const LARGE := Vector3(0.150, 0.600, 0.800)
const AWAY := Vector3(0.150, 0.600, 0.800)
const MINI := Vector2(50, 71)
const CARD := Vector2(228, 325)
const PLAN := Vector2(268, 174)
const TOLD := Rect2(1196, 112, 364, 560)

var page := Page.TEAM
## The place whose cards are open.
var place := 1
var _selection: Node
var _screen: Control
var _team := Control.new()
var _over := Control.new()
var _deal := DealPart.new()
var _shade := ColorRect.new()
var _go: GoButton
var _told := Control.new()


func setup(screen: Control, selection: Node) -> void:
	name = "HelperPart"
	_screen = screen
	_selection = selection
	for part: Control in [self, _team, _over, _told]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_team)
	_shade.material = GlassKit.paint(_night(), {})
	# From x = -1200 to 2800 of the canvas: the figure ends at 480 (0.42).
	_shade.position = Vector2(-1200, -600)
	_shade.size = Vector2(4000, 2100)
	_shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(_shade)
	add_child(_over)
	add_child(_deal)
	_deal.setup(screen, selection)
	hide()


## Dark where the cards lie, less over the figure on the left.
static func _night() -> Shader:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;
uniform float left = 0.30;
uniform float right = 0.80;
uniform vec3 far = vec3(0.008, 0.030, 0.070);
void fragment() { float way = smoothstep(0.36, 0.46, UV.x); COLOR = vec4(mix(vec3(0.008, 0.030, 0.070), far, way), mix(left, right, way)); }"
	return shader


func covers() -> bool:
	return visible and page != Page.TEAM


## Where the figure of this place stands; Vector3.ZERO for one that is not to be seen.
func spot(index: int) -> Vector3:
	if page == Page.TEAM:
		return SPOTS[index]
	if page == Page.DEAL:
		return _deal.spot(index)
	return LARGE if page == Page.CARDS and index == place else Vector3.ZERO


func open_cards(index: int) -> void:
	place = index
	_open(Page.CARDS)


func open_plans() -> void:
	_open(Page.PLANS)


## The choices before a Super Villain match (VillainDeal).
func open_deal() -> void:
	_deal.open()
	_open(Page.DEAL)


func dealing() -> bool:
	return visible and page == Page.DEAL


func _open(next: Page) -> void:
	_screen.close_board()
	page = next
	_selection._sound("dock_open" if next != Page.TEAM else "click")
	_screen.refresh()
	if next != Page.TEAM:
		_over.modulate.a = 0.0
		create_tween().tween_property(_over, "modulate:a", 1.0, 0.18)


## Esc and the arrow.
func step_back() -> bool:
	if not covers():
		return false
	_open(Page.TEAM)
	return true


func refresh() -> void:
	if not (_selection.villain_led() if page == Page.DEAL else _selection.commander()):
		page = Page.TEAM
	visible = (_selection.commander() or page == Page.DEAL) and not _selection._choosing_foe
	_shade.visible = covers()
	var paint := _shade.material as ShaderMaterial
	paint.set_shader_parameter("left", 0.18 if page in [Page.CARDS, Page.DEAL] else 0.80)
	paint.set_shader_parameter("right", 0.62 if page == Page.DEAL else 0.80)
	paint.set_shader_parameter("far", Vector3(0.105, 0.012, 0.030) if page == Page.DEAL else Vector3(0.008, 0.030, 0.070))
	for part: Control in [_team, _over]:
		for child in part.get_children():
			part.remove_child(child)
			child.queue_free()
	_team.visible = page == Page.TEAM
	_deal.visible = page == Page.DEAL
	if not visible:
		return
	match page:
		Page.TEAM:
			_show_team()
		Page.CARDS:
			_show_cards()
		Page.PLANS:
			_show_plans()
		Page.DEAL:
			_deal.refresh()


# ---------------------------------------------------------------- the team

func _show_team() -> void:
	var team: Array = _selection._selected
	if not team.is_empty():
		Kit.shade(LobbyKit.centered(_team, str(_selection._db.heroes[team[0]].name).to_upper(), SPOTS[0].x * 1600.0, 682, 32, Kit.PAPER, 0, 330.0))
	else:
		Kit.shade(LobbyKit.centered(_team, "DEIN HELD", SPOTS[0].x * 1600.0, 682, 28, Kit.SOFT))
	for i in range(1, SPOTS.size()):
		var x: float = SPOTS[i].x * 1600.0
		var id: String = team[i] if i < team.size() else ""
		Kit.shade(LobbyKit.centered(_team, "HELFER %d" % i if id.is_empty() else str(_selection._db.heroes[id].name).to_upper(), x, 540, 21, Kit.SOFT if id.is_empty() else Kit.PAPER, 0, 176.0))
		if id.is_empty():
			continue
		var key := Button.new()
		key.name = "Cards%d" % i
		key.tooltip_text = "Karten wählen"
		key.focus_mode = FOCUS_NONE
		key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		key.position = Vector2(x - 84, 570)
		key.size = Vector2(168, 104)
		_team.add_child(key)
		var own: Array = _selection.helping.of(_selection._db, id)
		for k in CommanderMode.CARDS:
			var rect := Rect2(Vector2(5 + k * 54, 4), MINI)
			if k < own.size():
				_picture(key, id, own[k], rect)
			else:
				_empty(key, rect)
		var enough := own.size() == CommanderMode.CARDS
		var words := LobbyKit.centered(key, "KARTEN WÄHLEN" if enough else "NOCH %d" % (CommanderMode.CARDS - own.size()), 84, 79, 16, Kit.SOFT if enough else LobbyKit.GOLD, 1)
		Kit.shade(words)
		key.mouse_entered.connect(func() -> void: key.modulate = Color(1.3, 1.25, 1.15))
		key.mouse_exited.connect(func() -> void: key.modulate = Color.WHITE)
		key.pressed.connect(open_cards.bind(i))


func _picture(parent: Control, hero: String, card: String, rect: Rect2) -> TextureRect:
	var found: Array = HelperChoice.fitting(_selection._db, hero).filter(func(one: Dictionary) -> bool: return one.id == card)
	var picture := HudSkin.picture(parent, _front(hero, found[0]) if not found.is_empty() else null, rect)
	picture.name = card
	return picture


static func _front(hero: String, card: Dictionary) -> Texture2D:
	var front := ActionArt.front(HeroCard.from_dict(card, hero))
	return front if front != null else TableStyle.portrait(hero)


static func _empty(parent: Control, rect: Rect2) -> void:
	var gap := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.06, 0.12, 0.6)
	style.border_color = Color(0.55, 0.80, 0.95, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	gap.add_theme_stylebox_override("panel", style)
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	gap.position = rect.position
	gap.size = rect.size
	parent.add_child(gap)


func _head(title: String, note: String) -> void:
	Glyph.key(_over, "back", Rect2(28, 28, 50, 46), "Zurück (Esc)").pressed.connect(step_back)
	var words := Kit.lettering(_over, title, Vector2(98, 22), 42, Kit.PAPER, 0, 640.0)
	Kit.lettering(_over, note, Vector2(116 + words.size.x, 34), 22, LobbyKit.GOLD, 1)


# ---------------------------------------------------------------- three cards of a helper

func _show_cards() -> void:
	var team: Array = _selection._selected
	if place >= team.size():
		page = Page.TEAM
		refresh.call_deferred()
		return
	var db: ContentDB = _selection._db
	var id: String = team[place]
	var own: Array = _selection.helping.of(db, id)
	_head("%s HILFT" % str(db.heroes[id].name).to_upper(), "WÄHLE 3 KARTEN MIT SPEZIALEFFEKT")
	var all: Array = HelperChoice.fitting(db, id) + db.heroes[id].deck.filter(func(card: Dictionary) -> bool: return card.has("special") and card.get("starting_hand", false))
	var columns := 4 if all.size() <= 8 else 5
	var rows := ceili(all.size() / float(columns))
	var factor := 1.0 if rows == 1 else minf(1.0, 0.90 if columns == 4 else 0.86)
	var dim := CARD * factor
	if rows * (dim.y + 16.0) > 520.0:
		dim *= 520.0 / (rows * (dim.y + 16.0))
	var gap := minf(262.0, (1040.0 - dim.x) / maxf(1.0, columns - 1.0)) if rows == 1 else dim.x + 18.0
	for i in all.size():
		var card: Dictionary = all[i]
		var starts: bool = card.get("starting_hand", false)
		var rect := Rect2(Vector2(500 + (i % columns) * gap, 116 + floori(i / float(columns)) * (dim.y + 16.0) + (70.0 if rows == 1 else 0.0)), dim)
		var button := PickCard.make(_over, str(card.id), _front(id, card), rect, card.id in own, not starts)
		if starts:
			Kit.shade(LobbyKit.centered(button, "STARTHAND", dim.x * 0.5, dim.y * 0.26, 24, LobbyKit.CORAL))
		else:
			button.pressed.connect(func() -> void:
				_selection.helping.toggle(db, id, str(card.id))
				_selection._sound()
				_screen.refresh())
	LobbyKit.pane(_over, Rect2(500, 668, 760, 142), LobbyKit.SKY)
	Kit.lettering(_over, "DEIN HELFERSTAPEL", Vector2(524, 678), 24)
	var at := 0
	for i in range(1, SPOTS.size()):
		for k in CommanderMode.CARDS:
			var rect := Rect2(524 + at * 60, 716, 54, 77)
			if i < team.size() and k < _selection.helping.of(db, team[i]).size():
				_picture(_over, team[i], _selection.helping.of(db, team[i])[k], rect).modulate.a = 1.0 if i == place else 0.62
			else:
				_empty(_over, rect)
			at += 1
	var done := GoButton.new(Rect2(1290, 690, 270, 90))
	done.name = "Done"
	_over.add_child(done)
	done.say("FERTIG" if own.size() == CommanderMode.CARDS else "NOCH %d" % (CommanderMode.CARDS - own.size()), own.size() == CommanderMode.CARDS)
	done.pressed.connect(func() -> void: step_back())


# ---------------------------------------------------------------- the Battle Plans

func _show_plans() -> void:
	var choice: HelperChoice = _selection.helping
	var spent := BattlePlans.cost(choice.plans)
	_head("KAMPFPLÄNE", "")
	LobbyKit.pane(_over, Rect2(330, 28, 320, 52), LobbyKit.SKY)
	Kit.lettering(_over, "%d VON %d PUNKTEN" % [spent, BattlePlans.BUDGET], Vector2(350, 39), 24)
	for i in BattlePlans.BUDGET:
		var pip := Polygon2D.new()
		var x := 566.0 + i * 38.0
		pip.polygon = PackedVector2Array([Vector2(x + 8, 42), Vector2(x + 32, 42), Vector2(x + 24, 66), Vector2(x, 66)])
		pip.color = LobbyKit.GOLD if i < spent else Color(0.45, 0.62, 0.78, 0.35)
		pip.antialiased = true
		_over.add_child(pip)
	var ids: Array = BattlePlans.all().keys()
	for i in ids.size():
		var id: String = ids[i]
		var on: bool = id in choice.plans
		var rect := Rect2(Vector2(44 + (i % 4) * 284, 112 + floori(i / 4.0) * 192), PLAN)
		var button := PickCard.make(_over, id, load(BattlePlans.all()[id].art), rect, on, choice.affordable(id))
		button.mouse_entered.connect(_tell.bind(id))
		button.pressed.connect(func() -> void:
			choice.toggle_plan(id)
			_selection._sound()
			_screen.refresh()
			_tell(id))
	Kit.body(_over, "Dunkel ist, was nicht mehr in deine 2 Punkte passt. Ein Klick auf eine gewählte Karte legt sie zurück. Mit weniger Punkten wird es schwerer.", 1100, 18, Kit.SOFT).position = Vector2(44, 706)
	LobbyKit.pane(_over, TOLD, LobbyKit.SKY)
	_told = Control.new()
	_told.mouse_filter = MOUSE_FILTER_IGNORE
	_told.position = TOLD.position
	_over.add_child(_told)
	_tell(choice.plans.back() if not choice.plans.is_empty() else "")
	_go = GoButton.new(Rect2(1196, 706, 364, 110))
	_go.name = "Play"
	_over.add_child(_go)
	_go.say("LÄDT …" if _selection._launching else "SPIELEN", _selection.can_launch())
	_go.pressed.connect(func() -> void: _selection._launch(true))


func _tell(id: String) -> void:
	for child in _told.get_children():
		_told.remove_child(child)
		child.queue_free()
	var plan: Dictionary = BattlePlans.all().get(id, {})
	Kit.lettering(_told, str(plan.get("name", "Deine Pläne")).to_upper(), Vector2(26, 18), 38, Kit.PAPER, 0, 312.0)
	if not plan.is_empty():
		Kit.lettering(_told, "1 PUNKT" if int(plan.cost) == 1 else "%d PUNKTE" % int(plan.cost), Vector2(26, 68), 21, LobbyKit.GOLD, 1)
	Kit.body(_told, str(plan.get("text", "Kampfpläne gelten die ganze Partie und verstärken meist deine Helferkarten.")), 312, 19).position = Vector2(26, 108)
	Kit.lettering(_told, "SO GEHT ES", Vector2(26, 330), 24)
	Kit.body(_told, "Wähle Pläne für höchstens 2 Punkte. Blaue Karten kosten 2, gelbe 1. Du darfst auch ohne Pläne spielen.", 312, 17, Kit.SOFT).position = Vector2(26, 366)
