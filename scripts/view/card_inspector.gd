extends Panel
## One pointer-transparent reader for the table. Only resolve a full storyline
## image after a short dwell, so scrolling through history stays lightweight.
const UI := preload("res://scripts/view/match_ui.gd")
const Glossary := preload("res://scripts/view/glossary.gd")
const WIDTH := 352.0
var source: Control
var _delay := Timer.new()
var _motion: Tween


func _ready() -> void:
	UI.panel(self)
	name = "CardInspector"
	z_index = 80
	hide()
	_delay.one_shot = true
	_delay.timeout.connect(_open)
	add_child(_delay)


func watch(control: Control, active: bool) -> void:
	if not active:
		if control == source:
			dismiss()
		return
	dismiss()
	if control is CardView:
		if not control.card.has_special() or control.card.special_text.is_empty():
			return
	elif not control is StoryStrip or control._hidden or control.modulate.a < 0.5:
		return
	source = control
	_delay.start(0.13 if control is StoryStrip else 0.10)


func dismiss() -> void:
	_delay.stop()
	if _motion:
		_motion.kill()
	source = null
	hide()
	UI.clear(self)


func _process(_delta: float) -> void:
	if visible:
		if not is_instance_valid(source) or not source.is_visible_in_tree() or source.modulate.a < 0.5:
			dismiss()
		else:
			_place()


func _place() -> void:
	var bounds := get_parent_control().size
	var rect := source.get_global_rect()
	if source is StoryStrip:
		position = Vector2(rect.get_center().x - size.x * 0.5, rect.end.y + 17)
	else:
		position = Vector2(rect.end.x + 18, rect.position.y + 18)
		if rect.get_center().x > bounds.x * 0.5:
			position.x = rect.position.x - size.x - 18
	position = position.clamp(Vector2(12, 12), (bounds - size - Vector2(12, 12)).max(Vector2(12, 12))).round()


func _open() -> void:
	if not is_instance_valid(source) or not source.is_visible_in_tree() or source.modulate.a < 0.5:
		dismiss()
		return
	var card: Variant = source.get("card")
	var y := 16.0
	var enemy := card is MasterPlanCard
	var accent := UI.CORAL if enemy else UI.SKY
	if source is StoryStrip:
		var strip := source as StoryStrip
		UI.title(self, "#%02d" % strip.number, Rect2(20, y, 44, 27), 20, accent)
		UI.title(self, strip.actor_name.to_upper(), Rect2(70, y, WIDTH - 90, 27), 21)
		y += 39
		var art_size := Vector2(264, 370)
		UI.print_card(self, card, Rect2(Vector2((WIDTH - art_size.x) * 0.5, y), art_size), accent)
		y += art_size.y + 12
		if strip.covered:
			UI.title(self, "NOCH AKTIV", Rect2(21, y, 112, 34), 16, UI.GOLD)
			var symbols := strip.drawn_symbols()
			for i in symbols.size():
				var icon: Texture2D = ActionArt.ICONS.get(symbols[i], preload("res://assets/textures/tokens/crisis.svg"))
				HudSkin.picture(self, icon, Rect2(138 + 35 * i, y, 32, 32))
			y += 38
	if not card.special_text.is_empty() and (enemy or card.has_special()):
		HudSkin.picture(self, HudSkin.art("special_sticker"), Rect2(18, y, 34, 34))
		UI.title(self, card.name.to_upper(), Rect2(60, y, WIDTH - 79, 32), 23, UI.GOLD)
		UI.rule(self, y + 38, WIDTH, UI.GOLD)
		var text := UI.paragraph(self, card.special_text, Vector2(21, y + 49), WIDTH - 42, 17)
		y = text.position.y + text.size.y + 5
		var explained := Glossary.lines(card.special_text)
		if not explained.is_empty():
			UI.rule(self, y + 6, WIDTH, TableStyle.MUTED)
			var terms := UI.paragraph(self, explained, Vector2(21, y + 14), WIDTH - 42, 13, TableStyle.MUTED)
			y = terms.position.y + terms.size.y + 5
	size = Vector2(WIDTH, y + 15)
	pivot_offset = Vector2(WIDTH * 0.5, 0.0 if source is StoryStrip else size.y * 0.5)
	_place()
	_motion = UI.reveal(self)
