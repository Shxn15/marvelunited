class_name VillainGlass
extends PanelContainer
## WIP "Leiste und Knöpfe aus Glas": the window below the villain while the pointer rests on him:
## when he can be attacked, his BAM!, his overflow and how he wins.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Text := preload("res://scripts/view/hud_text.gd")
const WIDTH := 360.0
const INNER := WIDTH - 52.0
const HEAD := 128.0
const RED := [Color("#5a1020"), Color("#ff4a55")]
const AMBER := [Color("#4b2b10"), Color("#ffa24a")]

var _pane := GlassPane.new(Rect2(), {"corner": 20.0, "reach": 66.0, "light": GlassPane.CORAL, "body": Color(0.050, 0.030, 0.066), "solid": 0.95})
var _stack := VBoxContainer.new()
var _ground := Control.new()
var _open := 0.0
var _goal := 0.0


func _init() -> void:
	name = "VillainGlass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 45
	custom_minimum_size.x = WIDTH
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 26
	room.content_margin_right = 26
	room.content_margin_top = 8
	room.content_margin_bottom = 24
	add_theme_stylebox_override("panel", room)
	_stack.add_theme_constant_override("separation", 7)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.add_child(_pane)
	add_child(_ground)
	add_child(_stack)
	hide()


func present(game: GameController, texture: Texture2D, id: String, title: String) -> void:
	Kit.UI.clear(_stack)
	var villain := game.villain
	if texture != null:
		var place := VillainFaces.place(id, texture, Vector2(WIDTH - 80.0, 62.0), Vector2(118, 112))
		place.position.x = maxf(place.position.x, WIDTH - place.size.x)
		_pane.show_art(texture, place)
		var left: float = place.position.x + place.size.x * float(VillainFaces.box(id)[0])
		_pane.tune({"fade_left": Vector2(maxf(place.position.x, left - 46.0), left + 4.0), "fade_foot": Vector2(HEAD - 12.0, HEAD)})
	var head := _row(HEAD - 14.0)
	Kit.shade(Kit.lettering(head, title.to_upper(), Vector2(0, 2), 38, Kit.PAPER, 0, 178.0))
	# A group has no single state; while Sentinels hunt, their boss is not there yet.
	var hunt := game.hunting()
	var state := Kit.UI.paragraph(head, "" if game.six or hunt else Text.villain_state(game), Vector2(0, 54), 172.0, 15, Color("#9fe9c0") if game.can_damage_villain() else Kit.SOFT)
	state.add_theme_font_override("font", Kit.UI.body)
	if not villain.bam_text.is_empty() and not hunt:
		_rule(RED, "BAM!", preload("res://assets/textures/tokens/bam.svg"), Rect2(-7, 5, 42, 28), villain.bam_text)
	if not villain.overflow_text.is_empty():
		_rule(AMBER, "ÜBERLAUF", LocationView.TOKENS.thug, Rect2(2, 7, 24, 24), villain.overflow_text)
	_missions(villain.behaviour.own_missions())
	var about := (villain.description + ("\n" + villain.ko_text if hunt else "")).strip_edges()
	if not about.is_empty():
		Kit.body(_stack, about, INNER, 15, Color("#ffb38a"))
	var plan := game.revealed_top_plan()
	if plan != null:
		Kit.body(_stack, "Orb of Agamotto · " + plan.describe(), INNER, 15, Kit.GOLD)
	reset_size()


## The missions he works on himself.
func _missions(missions: Array) -> void:
	if missions.is_empty():
		return
	var row := _row(38)
	Kit.strip(row, Rect2(-12, 0, INNER + 24, 38), RED)
	Kit.lettering(row, "SEINE MISSIONEN", Vector2(2, 6), 19, Kit.PAPER, 0, 128.0)
	for i in missions.size():
		var x := INNER - (missions.size() - i) * 72.0
		HudSkin.picture(row, MissionDashboard.TOKENS[missions[i].token], Rect2(x, 7, 24, 24))
		Kit.lettering(row, "%d/%d" % [missions[i].progress, missions[i].slots], Vector2(x + 27, 7), 20)


func _row(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(INNER, height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(node)
	return node


func _rule(colors: Array, title: String, icon: Texture2D, box: Rect2, text: String) -> void:
	var row := _row(38)
	Kit.strip(row, Rect2(-12, 0, INNER + 24, 38), colors)
	HudSkin.picture(row, icon, box).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Kit.lettering(row, title, Vector2(42, 3), 24)
	Kit.body(_stack, text, INNER, 15)


func open(on: bool) -> void:
	_goal = 1.0 if on else 0.0
	if on:
		show()


## The window slides out of the rail and back into it.
func _process(delta: float) -> void:
	_open = move_toward(_open, _goal, delta / (0.30 if _goal > 0.0 else 0.18))
	visible = _open > 0.0
	var out := 1.0 - pow(1.0 - _open, 3.0)
	_pane.lay(Rect2(-_ground.position, Vector2(WIDTH, lerpf(40.0, maxf(size.y, HEAD), out))))
	_pane.modulate.a = clampf(_open * 4.0, 0.0, 1.0)
	_stack.modulate.a = smoothstep(0.45, 1.0, _open)
