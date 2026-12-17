extends Panel
## Two high-impact choices with a dedicated visual hierarchy. The ordinary
## option list remains the fallback for other rules.
const UI := preload("res://scripts/view/match_ui.gd")
const WIDTH := 498.0
const BUTTON := Vector2(454, 91)
var _request := {}
var _motion: Tween
var _source := false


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
	if game.waiting or not (next.has("prevent_spawn") or next.has("swap_source")):
		if visible:
			UI.clear(self)
			_request = {}
			hide()
		return false
	if visible and is_same(_request, next):
		return true
	_request = next
	UI.clear(self)
	_source = next.has("swap_source")
	if _source:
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


func _choose(game: GameController, index: int) -> void:
	if visible and is_same(_request, game.pending):
		game.resolve_choice(index)
