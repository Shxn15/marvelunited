class_name MasterPlanView
extends Control
## Thin, fixed left-hand print. Each lit cutout samples the same front texture
## as the card, including the text, so the print can lift without a second asset.

const WIDTH := 256.0
const PRINT := Vector2(190,266) # reference coordinates of the three card layouts
const INK := Color("#071528")
const GOLD := Color("#ffcf42")
const BELOW_GAP := 34.0
## Largest height of print and texts: the villain's deck stands below them.
const ROOM := 670.0
const PALE := Color("#fff9d8")
const LEFT := [Vector2(5,230),Vector2(25,190),Vector2(68,210),Vector2(47,252)]
const RIGHT := [Vector2(121,210),Vector2(162,190),Vector2(183,231),Vector2(141,252)]
const CENTER := [Vector2(70,212),Vector2(83,212),Vector2(86,203),Vector2(94,198),
	Vector2(102,202),Vector2(106,212),Vector2(118,212),Vector2(118,258),Vector2(70,258)]
const TEXT := [Vector2(9,178),Vector2(20,168),Vector2(170,168),Vector2(182,178),Vector2(182,258),Vector2(9,258)]
const BURST := [Vector2(101,137),Vector2(120,130),Vector2(117,116),Vector2(133,124),
	Vector2(149,114),Vector2(151,125),Vector2(174,125),Vector2(165,153),Vector2(152,151),
	Vector2(153,162),Vector2(135,156),Vector2(122,164),Vector2(118,154),Vector2(104,158),Vector2(111,147)]

var card: MasterPlanCard
var active := ""
var stages: Array[String] = []
var caption: Label
## A BAM! text that keeps standing on top while the next steps show theirs below it.
var held := HeldText.new()
var _below: Label
var _below_title := ""
## A question is open, and who answers it at another screen ("" = here).
var paused := false:
	set(value):
		paused = value
		queue_redraw()
var decider := ""
var deal := 0.0:
	set(value):
		deal = value
		if caption:
			caption.visible = deal >= 1.0
			_below.visible = caption.visible and not _below.text.is_empty()
		queue_redraw()
## The card is in the air (PlanSlam); it is shown here from the impact on.
var thrown := false
var _front: Texture2D
var _back: Texture2D
var _villain: VillainState
var _origin: Rect2
var _height := 365.0
var _title := ""
var _age := 0.0
var _regions: Array[PackedVector2Array] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	caption = _text()
	_below = _text()
	hide()


func _text() -> Label:
	var label := TableStyle.title("",16)
	label.add_theme_font_override("font",TableStyle.body_font)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size.x = WIDTH - 22
	label.add_theme_constant_override("line_spacing",1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.resized.connect(_arrange)
	add_child(label)
	return label


func _arrange() -> void:
	if _below != null:
		_below.position = Vector2(11,caption.position.y + caption.size.y + BELOW_GAP)
	queue_redraw()


func take(plan: MasterPlanCard, villain: VillainState, deck: DeckTray) -> void:
	card = plan
	_villain = villain
	_front = ActionArt.front(card)
	_back = deck.covers[0]
	_origin = deck.draw_origin()
	_origin.position -= global_position
	_height = roundf(WIDTH / _front.get_size().aspect()) if _front else 365.0
	size = Vector2(WIDTH,_height)
	caption.position = Vector2(11,_height + 44)
	stages.clear()
	if not card.order.is_empty() and not card.bam:
		stages.append_array(["move","bam"] if card.activate_all else ["move","bam","add"])
	elif card.movement not in ["stone","none"]:
		stages.append("move")
	if card.bam:
		stages.append("bam")
	if card.special_before_spawn and not card.special_effects.is_empty():
		stages.append("special")
	if not card.spawn.get("center",[]).is_empty():
		stages.append("center")
	if not card.spawn.get("left",[]).is_empty() or not card.spawn.get("right",[]).is_empty():
		stages.append("sides")
	if not card.special_before_spawn and not card.special_effects.is_empty():
		stages.append("special")
	paused = false
	deal = 0.0
	held.drop()
	focus("", "Masterplan",card.name)
	show()


func clear() -> void:
	hide()
	card = null
	_front = null
	_back = null
	_villain = null
	active = ""
	_regions.clear()


func focus(key: String, heading: String, message: String) -> void:
	active = key
	_age = 0.0
	_regions.clear()
	# Without a revealed plan (the view was cleared) there is no card region to mark.
	match key:
		"move":
			if card != null:
				_regions.append(_arrow())
		"bam":
			if card != null and card.bam:
				_regions.append(PackedVector2Array(BURST))
		"special":
			_regions.append(PackedVector2Array(TEXT))
		"center":
			_regions.append(PackedVector2Array(CENTER))
		"sides":
			if card != null and not card.spawn.get("left",[]).is_empty():
				_regions.append(PackedVector2Array(LEFT))
			if card != null and not card.spawn.get("right",[]).is_empty():
				_regions.append(PackedVector2Array(RIGHT))
	describe(heading,message)


func six_focus(key: String, title: String, message: String, row: int) -> void:
	active = key
	_age = 0.0
	_regions.clear()
	# Without a revealed plan (the view was cleared) there is no card region to mark.
	if card == null:
		describe(title,message)
		return
	var area: Rect2
	if key == "move":
		var stride := 22.0 if card.activate_all else 37.0
		area = Rect2(11,37+stride*row,87,stride-1)
		_regions.append(_arrow())
	elif key == "bam":
		area = Rect2(103,117,73,43)
	else:
		area = Rect2(108,164+46*row,61,44)
	_regions.append(PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)]))
	describe(title,message)


func describe(heading: String, message: String) -> void:
	_set_texts(heading, message, held.stands(message))
	if _below.visible and _bottom() > ROOM:
		# Two long texts: the new one takes the place.
		held.drop()
		_set_texts(heading, message, false)


func _set_texts(heading: String, message: String, stands: bool) -> void:
	_title = (held.title if stands else heading).to_upper()
	caption.text = held.text if stands else message
	caption.size.y = 0
	_below_title = heading.to_upper()
	_below.text = message if stands else ""
	_below.visible = stands and caption.visible
	_below.size.y = 0
	_arrange()


func _bottom() -> float:
	if _below.visible:
		return _below.position.y + _below.size.y + 43
	return caption.position.y + maxf(46.0,caption.size.y) + 43


func _arrow() -> PackedVector2Array:
	# The arrow moves up on the BAM! layout. Follow its silhouette down
	# around the number, leaving the neighbouring burst outside the halo.
	if card.movement in ["charge","empty","illusion","most_civilians","most_cards","plan","most_thugs","fewest_cards"]:
		var x := 98 if card.direction == 1 else 94
		return PackedVector2Array([Vector2(x,42), Vector2(x+72,42),Vector2(x+72,122),Vector2(x,122)])
	var mid := Vector2(134,85 if card.bam else 112)
	var points := PackedVector2Array([mid+Vector2(-1,-33),mid+Vector2(1,-41),mid+Vector2(34,-17),mid+Vector2(22,-14)])
	for i in 23:
		points.append(mid + Vector2.RIGHT.rotated(lerpf(-0.54,PI, i/22.0))*26.0)
	points.append(mid + Vector2(-24,-15))
	points.append(mid + Vector2(-15,-27))
	return points


func _process(delta: float) -> void:
	if visible and not paused and deal >= 1.0 and not _regions.is_empty():
		_age += delta
		queue_redraw()


func _draw() -> void:
	if not card:
		return
	if deal < 1.0:
		if not thrown:
			_flip()
		return
	var edge := TableStyle.panel(INK,0,4)
	edge.set_border_width_all(1)
	edge.border_color = Color("#84abca")
	edge.shadow_color = Color(0.01,0.02,0.07,0.65)
	edge.shadow_size = 9
	draw_style_box(edge,frame())
	if _front:
		if WipSettings.enabled(WipSettings.CARD_FEEL):
			CardPaper.draw_print(self,Rect2(Vector2.ZERO,size),_front,Rect2(Vector2.ZERO,_front.get_size()))
		else:
			draw_texture_rect(_front,Rect2(Vector2.ZERO,size),false)
		if not _regions.is_empty():
			var enter := 1.0 - pow(1.0-clampf(_age/0.22,0,1),3)
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.04,0.13,0.29*enter))
			for shape in _regions:
				_spotlight(shape,enter)
	else:
		DeckTray.draw_back(self,Rect2(Vector2.ZERO,size),_back,_villain.color,_villain.name)
	_footer(_bottom())


## The plate below print and texts.
func frame() -> Rect2:
	return Rect2(-4,-4,WIDTH+8,_bottom()+4)


func _flip() -> void:
	# The back lifts on an arc, turns edge-on and settles with a short overshoot.
	var t := smoothstep(0.0,1.0,deal)
	var arc := sin(PI*t)
	var center := _origin.get_center().lerp(size*0.5,t) + Vector2(71,-58)*arc
	var extent := _origin.size.lerp(size,t) * (1.0+0.12*arc)
	var angle := smoothstep(0.16,0.85,deal)*PI
	var width := maxf(0.014,absf(cos(angle)))
	draw_set_transform(center, -0.19*arc + 0.035*sin(TAU*t), Vector2(width,1))
	var box := Rect2(-extent*0.5,extent)
	draw_rect(box.grow(4),Color(0.01,0.03,0.08,0.85))
	if angle < PI/2.0 or not _front:
		DeckTray.draw_back(self,box,_back,_villain.color,_villain.name)
	else:
		draw_texture_rect(_front,box,false)
	draw_rect(box,Color(1,0.93,0.76,0.55*pow(sin(angle),4)))
	draw_set_transform(Vector2.ZERO)


func _spotlight(shape: PackedVector2Array, enter: float) -> void:
	var uv := PackedVector2Array()
	var polygon := PackedVector2Array()
	var bounds := Rect2(shape[0],Vector2.ZERO)
	for point in shape:
		bounds = bounds.expand(point)
	var center := bounds.get_center()/PRINT*size
	var pulse := 0.5+0.5*sin(_age*5.5)
	var lift := 0.20 if active == "bam" else 0.105 if active == "special" else 0.035
	var zoom := 1.0 + lift * (enter+sin(PI*enter)*0.25)
	for point in shape:
		uv.append(point/PRINT)
		polygon.append(center+(point/PRINT*size-center)*zoom)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	var strength := enter*(0.78+0.22*pulse)
	for i in [4,3,2,1]:
		draw_polyline(outline,Color(1.0,0.58,0.04,strength*0.44/i),4.0+4.0*i,true)
	draw_colored_polygon(polygon,Color.WHITE,uv,_front)
	draw_polyline(outline,Color(GOLD,enter),4.0,true)
	draw_polyline(outline,Color(PALE,strength),1.6,true)


func _footer(bottom: float) -> void:
	var idx := stages.find(active)
	var y := _height + 5.0
	for i in stages.size():
		var length := WIDTH / stages.size()
		draw_rect(Rect2(i*length,y,length-2,3),GOLD if i == idx else Color("#6094b9") if i < idx else Color("#284766"))
	var width := WIDTH-65 if idx >= 0 else WIDTH-22
	var fs := TableStyle.fit(_title,TableStyle.display_font,21,width)
	draw_string(TableStyle.display_font,Vector2(11,y+31),_title,HORIZONTAL_ALIGNMENT_LEFT,width,fs,GOLD)
	if idx >= 0:
		draw_string(TableStyle.name_font,Vector2(WIDTH-57,y+30),"%d / %d" % [idx+1,stages.size()],HORIZONTAL_ALIGNMENT_RIGHT,45,15,TableStyle.MUTED)
	if _below.visible:
		var above := _below.position.y
		draw_rect(Rect2(11,above-29,WIDTH-22,1),Color(GOLD,0.35))
		draw_string(TableStyle.display_font,Vector2(11,above-4),_below_title,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-22,
			TableStyle.fit(_below_title,TableStyle.display_font,18,WIDTH-22),GOLD)
	if paused:
		draw_string(TableStyle.name_font,Vector2(11,bottom-13),"DEINE ENTSCHEIDUNG" if decider.is_empty() else decider.to_upper() + " ENTSCHEIDET",HORIZONTAL_ALIGNMENT_LEFT,WIDTH-22,15,GOLD)
	else:
		draw_style_box(TableStyle.panel(Color("#c4dff4"),0,3),Rect2(11,bottom-31,84,22))
		draw_string(TableStyle.name_font,Vector2(11,bottom-15),"LEERTASTE",HORIZONTAL_ALIGNMENT_CENTER,84,14,INK)
		draw_string(TableStyle.body_font,Vector2(102,bottom-14),"Schritt überspringen",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TableStyle.MUTED)
