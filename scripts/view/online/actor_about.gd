class_name ActorAbout
extends Control
## Beside the list of the online lobby (ActorTray): what the hero on show is good at, or how the
## opponent is beaten, and the button that takes it.

signal taken

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")
const FoeProfile := preload("res://scripts/view/villain_profile.gd")
const WIDE := 372.0
const SYMBOLS := ["ANGRIFF", "BEWEGUNG", "HELDENTAT", "JOKER"]
const MOST := 12

var button: LobbyButton
var _facts := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Line2D.new()
	line.width = 1.4
	line.default_color = Color(0.55, 0.80, 1.0, 0.28)
	line.antialiased = true
	line.points = PackedVector2Array([Vector2(-8, 4), Vector2(-8, 350)])
	add_child(line)
	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_facts)
	button = LobbyButton.new(self, Rect2(12, 288, 364, 56), 25)
	button.name = "Take"
	button.pressed.connect(func() -> void: taken.emit())


func _clear(title: String, line: String) -> void:
	for child in _facts.get_children():
		_facts.remove_child(child)
		child.queue_free()
	Kit.lettering(_facts, title.to_upper(), Vector2(12, -4), 40, Kit.PAPER, 0, 340.0)
	Kit.lettering(_facts, line, Vector2(13, 48), 16, LobbyKit.GOLD, 1, WIDE)


func show_hero(actor: Dictionary) -> void:
	var hero := Breakdown.new(actor)
	_clear(hero.title, "%s  ·  %d KARTEN  ·  %d SPEZIAL" % [Breakdown.ROLES[hero.role], hero.cards, hero.special_count])
	Kit.body(_facts, Breakdown.HINTS[hero.role], WIDE - 6.0, 15, Color("#cfe6f5")).position = Vector2(14, 76)
	for i in SYMBOLS.size():
		var y := 134.0 + i * 33.0
		HudSkin.picture(_facts, HudSkin.art(str(Breakdown.SYMBOLS[i]) + "_sticker"), Rect2(10, y - 3.0, 31, 31))
		Kit.lettering(_facts, SYMBOLS[i], Vector2(50, y + 2.0), 17, Kit.SOFT, 1)
		var fields := Fields.new(hero.counts[i], Breakdown.COLORS[i])
		fields.position = Vector2(160, y + 6.0)
		_facts.add_child(fields)
		var count := Kit.lettering(_facts, str(hero.counts[i]), Vector2(0, y - 3.0), 25)
		count.position.x = WIDE - count.size.x


func show_foe(actor: Dictionary, team_size: int) -> void:
	var pack := RosterCatalog.expansion(actor)
	_clear(actor.name, "%s  ·  %s" % ["SCHURKE" if pack == "Nicht zugeordnet" else pack.to_upper(), FoeProfile.health_text(actor, team_size)])
	var text := str(actor.get("description", ""))
	var bam := str(actor.get("bam", {}).get("summary", ""))
	if not bam.is_empty():
		text += "\n[b]BAM![/b] " + bam
	var body := Kit.body(_facts, text, WIDE - 6.0, 15, Color("#ffdcd8"))
	body.position = Vector2(14, 78)
	# The longest rules end above the button.
	body.fit_content = false
	body.scroll_active = true
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	body.size = Vector2(WIDE - 6.0, 200)


## How often a symbol is in the deck, as on the selection screen.
class Fields extends Control:
	var _amount := 0
	var _tone := Color.WHITE

	func _init(amount: int, tone: Color) -> void:
		_amount = amount
		_tone = tone
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in MOST:
			var x := i * 12.6
			draw_colored_polygon(PackedVector2Array([Vector2(x + 4.0, 0), Vector2(x + 13.6, 0), Vector2(x + 9.6, 13), Vector2(x, 13)]), _tone if i < _amount else Color(0.30, 0.48, 0.64, 0.34))
