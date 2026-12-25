class_name OnlineNote
extends Control
## What an online match adds to the screen: who has the next decision, at the place where a
## player ends the turn, and news about the others for a few seconds below the top rail.

const PLATE := Vector2(185, 47)
const TOP := HudState.TOP_H + 58.0
const WIDEST := 900.0
## So long the news stay (seconds).
const STAY := 7.0

var _game: GameController
var _column: Control
var _turn := Label.new()
var _news := PanelContainer.new()
var _text: Label
var _age := STAY


func _init(game: GameController) -> void:
	name = "OnlineNote"
	_game = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn.name = "Turn"
	_turn.size = PLATE
	_turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn.add_theme_color_override("font_color", GlassKit.SOFT)
	add_child(_turn)
	_news.name = "News"
	_news.z_index = 60
	HudSkin.plate(_news, Vector4(20, 8, 26, 11))
	_text = TableStyle.title("", 21, HudSkin.PAPER)
	_text.add_theme_font_override("font", HudSkin.heading)
	_news.add_child(_text)
	_news.hide()
	add_child(_news)
	_turn.hide()


## The column of the buttons that end the turn.
func stand_at(column: Control) -> void:
	_column = column


func say(text: String) -> void:
	_text.text = text
	_age = 0.0
	_news.show()
	_news.reset_size()
	_process(0.0)


## In the look of the buttons that otherwise stand there.
func _name(words: String) -> void:
	var glass := WipSettings.enabled(WipSettings.GLASS_HUD)
	var font: Font = GlassKit.Art._type(0) if glass else HudSkin.heading
	_turn.text = words
	_turn.add_theme_stylebox_override("normal", GlassKey.make(Color(GlassKey.LINE, 0.3), GlassKey.FILL) if glass else HudSkin.panel("panel_dark"))
	_turn.add_theme_font_override("font", font)
	_turn.add_theme_font_size_override("font_size", TableStyle.fit(words, font, 21 if glass else 17, PLATE.x - 28.0))
	_turn.size = PLATE


func _process(delta: float) -> void:
	var who := _game.away_player()
	_turn.visible = not who.is_empty() and not _game.waiting
	if _turn.visible:
		var words := who.to_upper() + (" IST DRAN" if _game.pending.is_empty() else " WÄHLT")
		if _turn.text != words:
			_name(words)
		_turn.global_position = _column.global_position + Vector2(0, _column.size.y - PLATE.y)
	_age += delta
	if _news.visible:
		var fit := minf(1.0, WIDEST / maxf(1.0, _news.size.x))
		_news.scale = Vector2.ONE * fit
		_news.position = Vector2(roundf((size.x - _news.size.x * fit) * 0.5), TOP - 18.0 * (1.0 - smoothstep(0.0, 0.25, _age)))
		_news.modulate.a = smoothstep(0.0, 0.2, _age) * (1.0 - smoothstep(STAY - 0.5, STAY, _age))
		_news.visible = _age < STAY
