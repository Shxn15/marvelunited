extends Panel
## Two high-impact choices with a dedicated visual hierarchy. The ordinary
## option list remains the fallback for other rules.
const UI := preload("res://scripts/view/match_ui.gd")
const WIDTH := 498.0
const BUTTON := Vector2(454, 91)
var _request := {}
var _motion: Tween
var _source := false
## The button of every answer.
var _answers: Array[Button] = []


func _ready() -> void:
	name = "DecisionPanel"
	UI.panel(self)
	z_index = 32
	hide()
	get_parent_control().resized.connect(_place)


func _place() -> void:
	var center := get_parent_control().size * 0.5
	position = (center - size * 0.5).round()
	if _source:
		position.y = center.y * 2 - 468
	else:
		position.x = maxf(326.0, position.x)
	pivot_offset = size * 0.5


func present(game: GameController) -> bool:
	var next := game.pending
	var kind := str(next.get("kind", ""))
	if game.waiting or not (next.has("prevent_spawn") or next.has("swap_source") or kind in ["chaos_pick", "ouch", "reinforce"]):
		if visible:
			UI.clear(self)
			_request = {}
			hide()
		return false
	if visible and is_same(_request, next):
		return true
	_request = next
	UI.clear(self)
	_answers.clear()
	_source = next.has("swap_source")
	if kind == "chaos_pick":
		_chaos_choice(game)
	elif kind == "ouch":
		_ouch(game)
	elif kind == "reinforce":
		_recruit(game)
	elif _source:
		size = Vector2(WIDTH, 96)
		UI.title(self, "KARTENTAUSCH    /    1 VON 2", Rect2(20, 13, WIDTH - 40, 26), 16, UI.SKY, true)
		UI.title(self, next.prompt, Rect2(20, 39, WIDTH - 40, 38), 27, UI.GOLD, true)
	else:
		_prevent(game, next.prevent_spawn)
	_place()
	if _motion:
		_motion.kill()
	_motion = UI.reveal(self, 0.21)
	return true


func _prevent(game: GameController, data: Dictionary) -> void:
	var loc: LocationState = game.locations[data.location]
	var actors: Array = data.heroes
	var token: Texture2D = LocationView.TOKENS[data.token]
	size = Vector2(WIDTH, 408)
	var tag := UI.title(self, loc.name.to_upper(), Rect2(23, 16, 317, 28), 21, UI.SKY)
	tag.name = "Location"
	HudSkin.picture(self, preload("res://assets/textures/tokens/bam.svg"), Rect2(384, 10, 87, 51))
	UI.title(self, "Handlanger aufhalten?", Rect2(22, 43, 382, 40), 32)
	UI.rule(self, 89, WIDTH, UI.GOLD)
	var row := 101.0
	for i in actors.size():
		var hero: HeroState = actors[i]
		var face := HudSkin.Portrait.new(hero.id, false)
		face.position = Vector2(22 + i * 46, row)
		face.scale = Vector2.ONE * 0.54
		add_child(face)
	var left := 31 + 46 * actors.size()
	var names: PackedStringArray = []
	for hero: HeroState in actors:
		names.append(hero.name + (" (geschützt)" if hero.invulnerable else ""))
	var label := UI.paragraph(self, " · ".join(names), Vector2(left, row), WIDTH - left - 21, 15, TableStyle.MUTED)
	var height := maxf(label.size.y, 42)
	label.position.y += (height - label.size.y) * 0.5
	row += height + 12
	for i in _request.options.size():
		var block := bool(_request.options[i].value)
		var heading := "Aufhalten" if block else "Durchlassen"
		var summary := "1 Handlanger kommt hinzu."
		if loc.free_slots() <= 0:
			summary = "Ort voll. 1 Handlanger löst Überlauf aus."
		if block:
			summary = "Jeder Held hier erleidet 1 Schaden." if actors.size() != 1 else "%s erleidet 1 Schaden." % actors[0].name
		var btn := UI.ThemeArt.button(self, "", Rect2(Vector2(22, row), BUTTON), 18, "ruby" if block else "")
		btn.name = "Prevent" if block else "Allow"
		btn.pivot_offset = BUTTON * 0.5
		HudSkin.picture(btn, HudSkin.art("life") if block else token, Rect2(13, 21, 47, 47))
		UI.title(btn, "−1" if block else "+1", Rect2(64, 21, 44, 44), 27, UI.GOLD, true)
		UI.title(btn, heading.to_upper(), Rect2(118, 10, 292, 30), 22)
		UI.title(btn, summary, Rect2(118, 41, 303, 31), 18, TableStyle.PAPER)
		btn.mouse_entered.connect(_emphasize.bind(btn, true))
		btn.mouse_exited.connect(_emphasize.bind(btn, false))
		btn.pressed.connect(_choose.bind(game, i))
		_answers.append(btn)
		btn.modulate.a = 0
		var tween := btn.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(btn, "position:x", 22.0, 0.19).from(41.0).set_delay(0.055 * i)
		tween.tween_property(btn, "modulate:a", 1.0, 0.17).set_delay(0.055 * i)
		row += BUTTON.y + 8
	size.y = row + 12


func _emphasize(btn: Button, active: bool) -> void:
	if btn.has_meta("motion"):
		btn.get_meta("motion").kill()
	var tween := btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	btn.set_meta("motion", tween)
	tween.tween_property(btn, "scale", Vector2.ONE * (1.025 if active else 1.0), 0.13)


## The bot shows what it is about to choose.
func point(index: int) -> void:
	if index < _answers.size():
		_answers[index].pivot_offset = _answers[index].size * 0.5
		_emphasize(_answers[index], true)
		HudSkin.light(_answers[index])


func _choose(game: GameController, index: int) -> void:
	if visible and is_same(_request, game.pending):
		game.resolve_choice(index)


func _chaos_choice(game: GameController) -> void:
	size = Vector2(684, 584)
	UI.title(self, "VIERTE WAND DURCHBROCHEN", Rect2(16, 13, 652, 37), 26, UI.GOLD, true)
	UI.title(self, "Welche Karte soll das Chaos anrichten?", Rect2(16, 54, 652, 28), 18, UI.SKY, true)
	for i in 2:
		var opt: Dictionary = _request.options[i]
		var b := UI.ThemeArt.button(self, "", Rect2(19 + 330*i, 92, 317, 468), 18)
		b.name = "ChaosCard%d" % i
		b.pivot_offset = b.size * 0.5
		HudSkin.picture(b, load(opt.art), Rect2(47, 15, 223, 302)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UI.title(b, opt.label.to_upper(), Rect2(12, 326, 293, 31), 21, UI.GOLD, true)
		UI.paragraph(b, opt.details, Vector2(17, 364), 283, 14)
		_wire(b, game, i)


func _ouch(game: GameController) -> void:
	size = Vector2(534, 231)
	var face := HudSkin.Portrait.new(_request.chooser.id, false)
	face.position = Vector2(22, 18)
	add_child(face)
	UI.title(self, "HAST DU „AUA!“ GERUFEN?", Rect2(114, 22, 398, 42), 28, UI.GOLD)
	UI.title(self, _request.chooser.name, Rect2(114, 64, 394, 30), 18, UI.SKY)
	for i in 2:
		var b := UI.ThemeArt.button(self, "", Rect2(21 + i * 252, 114, 240, 96), 18, "ruby" if i == 0 else "")
		UI.title(b, "AUA!" if i == 0 else "KEIN TON", Rect2(10, 9, 220, 37), 29, UI.ThemeArt.WHITE, true)
		UI.title(b, "%d Schaden" % _request.options[i].value, Rect2(10, 47, 220, 29), 18, UI.GOLD, true)
		_wire(b, game, i)


func _recruit(game: GameController) -> void:
	const Kit := preload("res://scripts/view/stats/stats_kit.gd")
	size = Vector2(864, 548)
	UI.title(self, "ERSATZ GESUCHT    /    −10 PUNKTE", Rect2(30, 17, 815, 34), 25, UI.GOLD)
	UI.title(self, _request.prompt, Rect2(30, 52, 815, 30), 19, UI.SKY)
	var list := Kit.scroll(self, Rect2(26, 93, 812, 427))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for i in _request.options.size():
		var opt: Dictionary = _request.options[i]
		var b := UI.ThemeArt.button(grid, "", Rect2(0, 0, 191, 96), 14)
		b.custom_minimum_size = Vector2(191, 96)
		Kit.portrait(b, opt.hero_id, Rect2(10, 10, 58, 76))
		var who := UI.paragraph(b, opt.label, Vector2(74, 10), 107, 14)
		who.position.y = (96 - who.size.y) * 0.5
		b.pressed.connect(_choose.bind(game, i))
		_answers.append(b)


func _wire(btn: Button, game: GameController, i: int) -> void:
	btn.pivot_offset = btn.size * 0.5
	btn.mouse_entered.connect(_emphasize.bind(btn, true))
	btn.mouse_exited.connect(_emphasize.bind(btn, false))
	btn.pressed.connect(_choose.bind(game, i))
	_answers.append(btn)
