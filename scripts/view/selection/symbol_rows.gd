class_name SymbolRows
extends Control
## How many of every symbol there are: its sticker, the number and a cell for each. For a hero these
## are the four actions in his deck, for an opponent what his master plans do. In rows, or in one
## line for a rail.

const STICKER := preload("res://scripts/view/selection/symbol_sticker.gdshader")
const CELLS := preload("res://scripts/view/selection/symbol_cells.gdshader")
const HERO := ["res://assets/gui/hud/attack_sticker.png", "res://assets/gui/hud/move_sticker.png", "res://assets/gui/hud/heroic_sticker.png", "res://assets/gui/hud/wild_sticker.png"]
const FOE := ["res://assets/textures/tokens/bam.svg", "res://assets/gui/hud/move_sticker.png", "res://assets/textures/tokens/thug.svg", "res://assets/gui/hud/special_sticker.png"]
const HERO_WORDS := ["Angriff", "Bewegung", "Heldentat", "Joker"]
const FOE_WORDS := ["BAM!", "Bewegung", "Platzierung", "Spezial"]
const HOT := [Color("#ff5b45"), Color("#8ee83c"), Color("#ffce3d"), Color("#c9a2ff")]
const DEEP := [Color("#b3122a"), Color("#127a3c"), Color("#d97a12"), Color("#6a35c8")]
const PAD := 24.0
const STICKER_PAD := 0.16
## Between two symbols of the line.
const GAP := 34.0
const GROW := 0.22

var values := [0, 0, 0, 0]
var _line := false
var _high := 64.0
var _room := 306.0
var _shown := [0.0, 0.0, 0.0, 0.0]
var _signs: Array[TextureRect] = []
var _numbers: Array[Label] = []
var _bars: Array[ColorRect] = []
var _way: Tween


## `high`: of a row, everything else follows from it. `room`: the longest a bar may get; whoever has
## more of a symbol gets narrower cells.
static func rows(high := 64.0, room := 306.0) -> SymbolRows:
	var all := SymbolRows.new()
	all._high = high
	all._room = room
	all.size = Vector2(high * 2.13 + room, high * 4.0)
	return all


## In one line, at most `room` wide; `size` is as wide as it needs after show_values().
static func line(high := 34.0, room := 900.0) -> SymbolRows:
	var all := SymbolRows.new()
	all._line = true
	all._high = high
	all._room = room
	all.size.y = high
	return all


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _build() -> void:
	for i in 4:
		var sign_of := TextureRect.new()
		sign_of.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sign_of.material = GlassKit.paint(STICKER, {"pad": STICKER_PAD})
		add_child(sign_of)
		_signs.append(sign_of)
		var number := GlassKit.lettering(self, "0", Vector2.ZERO, _number_size())
		number.add_theme_color_override("font_outline_color", Color("#0a0c18"))
		number.add_theme_constant_override("outline_size", int(_number_size() * 0.16))
		_numbers.append(number)
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.material = GlassKit.paint(CELLS, {})
		(bar.material as ShaderMaterial).set_shader_parameter("hot", HOT[i])
		(bar.material as ShaderMaterial).set_shader_parameter("deep", DEEP[i])
		add_child(bar)
		_bars.append(bar)


func _number_size() -> int:
	return int(_high * (0.97 if _line else 0.80))


## `counts` for a hero, or with `foe` for an opponent.
func show_values(counts: Array, foe := false, at_once := false) -> void:
	if _signs.is_empty():
		_build()
	values = counts.duplicate()
	var art := FOE if foe else HERO
	for i in 4:
		_signs[i].texture = load(art[i])
		_signs[i].tooltip_text = "%d× %s" % [counts[i], (FOE_WORDS if foe else HERO_WORDS)[i]]
		_signs[i].mouse_filter = Control.MOUSE_FILTER_PASS
		(_signs[i].material as ShaderMaterial).set_shader_parameter("bright", 1.0 if counts[i] > 0 else 0.34)
		_numbers[i].text = str(counts[i])
		_numbers[i].reset_size()
		_numbers[i].add_theme_color_override("font_color", GlassKit.PAPER if counts[i] > 0 else GlassKit.MUTED)
	_place(art)
	if _way != null:
		_way.kill()
	if at_once or not is_inside_tree():
		_grow(1.0, counts, counts)
		return
	_way = create_tween()
	_way.tween_method(_grow.bind(_shown.duplicate(), counts), 0.0, 1.0, GROW).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _grow(way: float, from: Array, to: Array) -> void:
	for i in 4:
		_shown[i] = lerpf(from[i], to[i], way)
		(_bars[i].material as ShaderMaterial).set_shader_parameter("count", _shown[i])


func _place(art: Array) -> void:
	var one := GlassKit.Art._type(0).get_string_size("4", HORIZONTAL_ALIGNMENT_LEFT, -1, _number_size()).x
	var step := minf(17.0 * _high / 34.0, (_room - _high * 9.16 - GAP * 3.0) / maxf(1.0, values.reduce(func(a: int, b: int) -> int: return a + b))) if _line \
		else minf(_high * 0.58, _room / maxf(1.0, values.max()))
	var gap := step * 0.18 if _line else minf(_high * 0.095, step * 0.20)
	var tall := _high * (0.53 if _line else 0.47)
	var x := 0.0
	for i in 4:
		var y := _high * 0.5 if _line else (i + 0.5) * _high
		var dim := _high * (1.21 if _line else 1.08) * (0.86 if art[i].ends_with("thug.svg") else 1.0) * (1.0 + 2.0 * STICKER_PAD)
		_signs[i].size = Vector2.ONE * dim
		_signs[i].position = Vector2(x + _high * (0.59 if _line else 0.61), y) - _signs[i].size * 0.5
		# The last figure of all numbers stands below the other.
		var right := x + _high * (1.68 if _line else 1.66) + one * 0.5
		_numbers[i].position = Vector2(right - _numbers[i].size.x, y - _numbers[i].size.y * 0.5)
		var long := maxf(1.0, values[i] * step - gap)
		var room := long if _line else _room
		_bars[i].size = Vector2(room, tall) + Vector2.ONE * PAD * 2.0
		_bars[i].position = Vector2(x + _high * (2.29 if _line else 2.13), y - tall * 0.5) - Vector2.ONE * PAD
		var paint := _bars[i].material as ShaderMaterial
		for part: Array in [["dim", Vector2(room, tall)], ["cell", step - gap], ["gap", gap]]:
			paint.set_shader_parameter(part[0], part[1])
		if _line:
			x += _high * 2.29 + values[i] * step + GAP
	if _line:
		size = Vector2(x - GAP, _high)


## Attack, move, heroic and wild in the deck of a hero.
static func of_hero(actor: Dictionary) -> Array:
	var sum := {Sym.ATTACK: 0, Sym.MOVE: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	for card: Dictionary in actor.get("deck", []):
		for symbol: String in card.get("symbols", []):
			if sum.has(symbol):
				sum[symbol] += int(card.get("count", 1))
	return sum.values()


## BAM!, moves, placings and special effects in the printed plans of an opponent.
static func of_foe(actor: Dictionary, team: int) -> Array:
	var sum := [0, 0, 0, 0]
	for card: MasterPlanCard in VillainState.from_dict(actor, team).deck.cards:
		sum[0] += int(card.bam)
		sum[1] += int(card.move != 0 or not card.movement.is_empty())
		sum[2] += int(not card.spawn.is_empty())
		sum[3] += int(not card.special_text.is_empty() or not card.special_effects.is_empty())
	return sum
