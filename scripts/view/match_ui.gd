extends RefCounted
## Shared metrics for the in-match reading panels. The regular font supports
## German mixed case, the condensed face is reserved for headings and numbers.
const ThemeArt := preload("res://scripts/view/hero_skin.gd")
const GOLD := ThemeArt.GOLD
const SKY := Color("#89dafa")
const CORAL := Color("#ff998c")
static var body := TableStyle._font("OpenSans-Semibold")


static func panel(node: Control) -> void:
	node.add_theme_stylebox_override("panel", HudSkin.panel("panel_dark"))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func title(parent: Control, text: String, rect: Rect2, fs: int, color := ThemeArt.WHITE, center := false) -> Label:
	return ThemeArt.label(parent, text, rect, fs, color, ThemeArt.bold, center)


static func paragraph(parent: Control, text: String, pos: Vector2, width: float, fs := 16, color := ThemeArt.WHITE) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", body)
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = pos
	label.size = Vector2(width, 0)
	parent.add_child(label)
	label.text = text
	label.size.y = label.get_minimum_size().y
	return label


static func rule(parent: Control, y: float, width: float, accent := SKY, inset := 20) -> void:
	for length: float in [width - inset * 2, 42.0]:
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = accent if length == 42 else Color("#385d80")
		bar.position = Vector2(inset, y)
		bar.size = Vector2(length, 2)
		parent.add_child(bar)


static func clear(parent: Control) -> void:
	for child in parent.get_children():
		if not child is Control:
			continue
		parent.remove_child(child)
		child.queue_free()


static func reveal(node: Control, duration := 0.16) -> Tween:
	node.show()
	node.modulate.a = 0.0
	node.scale = Vector2.ONE * 0.96
	var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 1.0, duration * 0.8)
	tween.tween_property(node, "scale", Vector2.ONE, duration)
	return tween


## A complete front with the aspect ratio of the actual scan. Never crop text
## or fall back to another card's artwork when a custom pack is incomplete.
static func print_card(parent: Control, card: Variant, rect: Rect2, rim: Color) -> Control:
	var holder := Control.new()
	holder.position = rect.position
	holder.size = rect.size
	holder.pivot_offset = rect.size * 0.5
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	if WipSettings.enabled(WipSettings.CARD_FEEL) and ActionArt.front(card) != null:
		_paper(holder, ActionArt.front(card), rim)
		return holder
	var frame := ThemeArt.box(holder, Rect2(Vector2.ZERO, rect.size).grow(4), ThemeArt.INK, rim, 10)
	var edge := frame.get_theme_stylebox("panel") as StyleBoxFlat
	edge.set_border_width_all(2)
	edge.shadow_color = Color("#010a1a98")
	edge.shadow_size = 12
	var art := ActionArt.front(card)
	if art != null:
		var front := HudSkin.picture(holder, art, Rect2(Vector2.ZERO, rect.size))
		front.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	elif card is HeroCard:
		var photo := TableStyle.hud_portrait(card.owner_id)
		if photo:
			var face := HudSkin.picture(holder, photo, Rect2(6, 8, rect.size.x - 12, rect.size.y - 100))
			face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title(holder, card.name, Rect2(4, rect.size.y - 88, rect.size.x - 8, 29), 20, GOLD, true)
		var step := minf(46.0, rect.size.x / maxi(1, card.symbols.size()))
		for i in card.symbols.size():
			var x: float = rect.size.x * 0.5 + (i - card.symbols.size() * 0.5) * step
			HudSkin.picture(holder, ActionArt.ICONS[card.symbols[i]], Rect2(x, rect.size.y - 53, step, step))
	else:
		title(holder, card.name, Rect2(8, 24, rect.size.x - 16, 38), 24, CORAL, true)
		paragraph(holder, card.describe().trim_prefix(card.name + "\n").trim_suffix(card.special_text).strip_edges(),
			Vector2(14, 77), rect.size.x - 28)
	return holder


## WIP card feel: the front as a sheet of paper with a thin rim instead of the frame.
static func _paper(holder: Control, front: Texture2D, rim: Color) -> void:
	var shown := front.get_size()
	shown *= minf(holder.size.x / shown.x, holder.size.y / shown.y)
	var paper := CardPaper.new()
	paper.dress(front, shown)
	paper.rim_color = rim.lightened(0.45)
	paper.rim = 0.75
	paper.lift = 0.6
	paper.place(holder.size * 0.5)
	holder.add_child(paper)
