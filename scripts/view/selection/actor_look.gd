class_name ActorLook
extends Control
## On the right of the selection: the hero or opponent who is looked at, only his name and his
## symbols; for an opponent also what he has to lose against this team.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const WIDE := 436.0
const LIFE := "res://assets/gui/hud/life.png"
const PLANS := "res://assets/gui/hud/masterplan.png"
var id := ""
var rows: SymbolRows
var _name: Label
var _icon := TextureRect.new()
var _life: Label
var _fs := 84
var _small := false


func _init(small := false) -> void:
	_small = small
	_fs = 72 if small else 84
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows = SymbolRows.rows(56.0 if small else 64.0, 322.0 if small else 306.0)
	rows.position = Vector2(-6, 92 if small else 104)
	add_child(rows)
	_name = Kit.lettering(self, "", Vector2.ZERO, _fs)
	Kit.shade(_name)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_life = Kit.lettering(self, "", Vector2.ZERO, 48)
	Kit.shade(_life)


func show_hero(actor: Dictionary) -> void:
	_say(actor, "", "")
	rows.show_values(SymbolRows.of_hero(actor))


func show_foe(actor: Dictionary, team: int) -> void:
	var life := ""
	var icon := LIFE
	if actor.has("members"):
		life = "%d × %d" % [actor.members.size(), team]
	elif actor.get("missions_win", false):
		pass
	elif actor.get("invulnerable", false) or not actor.has("health"):
		life = str(8 + team)
		icon = PLANS
	else:
		life = str(int(actor.health[str(team)]))
	_say(actor, life, icon)
	_life.tooltip_text = RosterCatalog.health_text(actor, team)
	rows.show_values(SymbolRows.of_foe(actor, team), true)


func _say(actor: Dictionary, life: String, icon: String) -> void:
	id = str(actor.id)
	_life.text = life
	_life.reset_size()
	_icon.visible = not life.is_empty()
	var room := WIDE - (_life.size.x + 74.0 if not life.is_empty() else 0.0)
	var words := str(actor.name).to_upper()
	var font := Kit.Art._type(0)
	var fs := TableStyle.fit(words, font, _fs, room)
	_name.text = words
	_name.add_theme_font_size_override("font_size", fs)
	_name.reset_size()
	# Smaller letters keep the foot of the line.
	_name.position = Vector2(0, (font.get_ascent(_fs) - font.get_ascent(fs)) * 0.86)
	if life.is_empty():
		return
	_icon.texture = load(icon)
	_icon.size = Vector2.ONE * 46.0
	var y := font.get_ascent(_fs) * 0.62
	_icon.position = Vector2(_name.size.x + 22.0, y - 23.0)
	_life.position = Vector2(_icon.position.x + 54.0, y - _life.size.y * 0.5)
