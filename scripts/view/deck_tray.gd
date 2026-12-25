class_name DeckTray
extends Control
## Kartenrücken der aktuellen Partie. Ein eigener Pfeil pro Tischseite.

signal expansion_changed
const CARD := Vector2(68, 96)
const STRIDE := 77
const TAB := 36
const INK := Color("#071222")
const TRIM := Color("#91b3d2")
var expanded := true
var covers: Array[Texture2D] = []
var _cover_ids := []
var slots: Array[Control] = []
var toggle: Button
var _actors: Array
var _hostile: bool
var _game: GameController
var _hovered := -1
var _slide: Tween
## WIP: the decks are stacks (DeckPiles).
var solid := false
var stride := STRIDE
var _piles := DeckPiles.new()
## Drawn over the stacks: their numbers and the label of the deck below the pointer.
var _over := Control.new()
var _openness := 1.0:
	set(value):
		_openness = value
		_layout()


func setup(game: GameController, hostile: bool) -> void:
	_game = game
	_hostile = hostile
	_actors = [game.villain] if hostile else game.heroes
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_LEFT if hostile else PRESET_BOTTOM_RIGHT)
	offset_top = -126
	offset_bottom = -18
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_preset(PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_piles)
	add_child(_over)
	for i in _actors.size():
		var actor = _actors[i]
		var back := ""
		if hostile:
			back = game.db.villains[actor.id].get("back","")
		var cover: Texture2D = load(back) if not back.is_empty() and ResourceLoader.exists(back) else TableStyle.hud_portrait(actor.id)
		covers.append(cover)
		_cover_ids.append(actor.id)
		var hit := Control.new()
		hit.size = CARD + Vector2(0,7)
		hit.mouse_entered.connect(_hover.bind(i))
		hit.mouse_exited.connect(_hover.bind(-1))
		add_child(hit)
		slots.append(hit)
	toggle = Button.new()
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.size = Vector2(TAB,40)
	for state in ["normal","hover","pressed"]:
		toggle.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	toggle.mouse_entered.connect(queue_redraw)
	toggle.mouse_exited.connect(queue_redraw)
	toggle.pressed.connect(_toggle)
	add_child(toggle)
	restyle()


## Flat backs or real stacks (WipSettings.SOLID_DECKS), which need a little more room.
func restyle() -> void:
	solid = WipSettings.enabled(WipSettings.SOLID_DECKS)
	stride = STRIDE if not solid else 82 if _actors.size() > 3 else 90
	var wide := _actors.size() * stride + TAB
	offset_left = 22 if _hostile else -wide - 22
	offset_right = 22 + wide if _hostile else -22
	toggle.position.y = 108 - 42
	if not solid:
		_piles.hide_all()
	_layout()


func _hover(index: int) -> void:
	_hovered = index
	queue_redraw()


func _layout() -> void:
	# Collapse into the corner, keeping only the handle on the table.
	var wide := float(_actors.size() * stride + TAB)
	toggle.position.x = (stride + (10 if solid else 0)) * _openness if _hostile else (wide-TAB) * (1.0-_openness)
	for i in slots.size():
		slots[i].position = Vector2((4 if solid else 0) if _hostile else TAB + 9 + i * stride + (5 if solid else 0), 4 + 128 * (1.0 - _openness))
		slots[i].visible = _openness > 0.0
	toggle.tooltip_text = ("Schurkendeck" if _hostile else "Heldendecks") + (" einklappen" if expanded else " ausklappen")
	queue_redraw()


func _toggle() -> void:
	expanded = not expanded
	_hovered = -1
	if _slide and _slide.is_valid():
		_slide.kill()
	_slide = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_slide.tween_property(self,"_openness",1.0 if expanded else 0.0,0.22)
	expansion_changed.emit()


## Where the cards of the i-th deck come from; a closed tray gives its handle.
func draw_origin(i := 0) -> Rect2:
	if not expanded:
		return toggle.get_global_rect()
	return Rect2(slots[clampi(i,0,slots.size()-1)].global_position,CARD)


func count_text(i: int) -> String:
	var count: int = _actors[i].deck.size()
	return "%s   ·   %d %s" % [_actors[i].name,count,"Karte" if count == 1 else "Karten"]


## Also used on the moving master plan until it turns edge-on.
static func draw_back(canvas: CanvasItem, box: Rect2, texture: Texture2D, color: Color, actor_name: String) -> void:
	if texture and WipSettings.enabled(WipSettings.CARD_FEEL):
		CardPaper.draw_back(canvas,box,texture,color)
		return
	canvas.draw_rect(box,INK)
	var inner := box.grow(-2.0)
	canvas.draw_rect(inner,color.darkened(0.55))
	if texture:
		var s := texture.get_size()
		var crop := Vector2(minf(s.x,s.y*CARD.aspect()),minf(s.y,s.x/CARD.aspect()))
		canvas.draw_texture_rect_region(texture, inner, Rect2((s-crop)*0.5,crop))
	else:
		canvas.draw_string(TableStyle.display_font,box.get_center()+Vector2(-12,10),actor_name.left(1),HORIZONTAL_ALIGNMENT_CENTER,24,24)
	canvas.draw_rect(inner,color.lightened(0.25),false,1.5)


func _draw() -> void:
	var tab := toggle.get_rect()
	draw_plate(self,tab,TableStyle.GOLD if toggle.is_hovered() else TRIM)
	var c := tab.get_center()
	var dy := 4.0 if expanded else -4.0
	draw_polyline(PackedVector2Array([c+Vector2(-8,-dy),c+Vector2(0,dy),c+Vector2(8,-dy)]),TableStyle.GOLD if toggle.is_hovered() else TRIM,3.3,true)
	_over.queue_redraw()
	if _openness <= 0.0:
		_piles.hide_all()
		return
	if solid:
		_draw_solid()
		return
	var feel := WipSettings.enabled(WipSettings.CARD_FEEL)
	for i in slots.size():
		var actor = _actors[i]
		var count: int = actor.deck.size()
		var box := Rect2(slots[i].position,CARD)
		var tint: Color = actor.color
		var active := _active(actor)
		if i == _hovered:
			box.position.y -= 5
		if i == _hovered or active:
			var rim := TableStyle.panel(INK,0,6 if feel else 3)
			rim.set_border_width_all(2)
			rim.border_color = TableStyle.GOLD
			rim.shadow_color = Color(1.0,0.69,0.12,0.43)
			rim.shadow_size = 8
			draw_style_box(rim,box.grow(2))
		if count == 0:
			draw_rect(box,Color("#081728dd"))
			draw_rect(box,tint,false,1.5)
			draw_string(TableStyle.name_font,box.position+Vector2(0,55),"LEER",HORIZONTAL_ALIGNMENT_CENTER,CARD.x,18)
			continue
		for layer in range(mini(3,count-1),0,-1):
			var paper := Rect2(box.position + Vector2(0,layer * 2.7),CARD)
			if feel:
				draw_colored_polygon(CardPaper.outline(paper,CardPaper.corner(CARD.x)),INK)
				draw_colored_polygon(CardPaper.outline(paper.grow(-0.7),CardPaper.corner(CARD.x)),TRIM)
			else:
				draw_rect(paper,INK)
				draw_rect(paper.grow(-1),TRIM)
		if _hostile and _game.gauntlet.stone_on_top(actor.deck):
			_draw_stone(box)
		else:
			_refresh_cover(i)
			var revealed: MasterPlanCard = _game.revealed_top_plan() if _hostile else null
			if revealed != null and not revealed.art.is_empty() and ResourceLoader.exists(revealed.art):
				var front: Texture2D = load(revealed.art)
				if front != null and feel:
					CardPaper.draw_print(self,box,front,Rect2(Vector2.ZERO,front.get_size()))
				elif front != null:
					draw_texture_rect(front, box, false)
				else:
					draw_back(self,box,covers[i],tint,actor.name)
			else:
				draw_back(self,box,covers[i],tint,actor.name)


func _active(actor: Variant) -> bool:
	return _game.phase == GameController.Phase.VILLAIN if _hostile else _game.phase in [GameController.Phase.HERO_PLAY,GameController.Phase.HERO_ACTIONS] and _game.active_hero() == actor


## The villain of a prelude and Nimrod come into a match that has begun.
func _refresh_cover(i: int) -> void:
	var actor: Variant = _actors[i]
	if _hostile and _game.prelude and _cover_ids[i] != actor.texture:
		_cover_ids[i] = actor.texture
		covers[i] = load(actor.texture)
	elif not (_hostile and _game.prelude) and actor.id != _cover_ids[i]:
		_cover_ids[i] = actor.id
		covers[i] = TableStyle.hud_portrait(actor.id)


func _draw_stone(box: Rect2) -> void:
	draw_rect(box, Color("#281c48"))
	draw_rect(box, TableStyle.GOLD, false, 2)
	var center := box.get_center()
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-29),center+Vector2(16,-9),center+Vector2(0,12),center+Vector2(-16,-9)]), TableStyle.GOLD)
	draw_string(TableStyle.name_font,box.position+Vector2(0,83),"STEIN",HORIZONTAL_ALIGNMENT_CENTER,CARD.x,16,TableStyle.GOLD)


## The place of a stack: lifted a little below the pointer.
func _pile_box(i: int) -> Rect2:
	return Rect2(slots[i].position + Vector2(0,8 - (6 if i == _hovered else 0)),CARD)


func _draw_solid() -> void:
	for i in slots.size():
		DeckPiles.ground(self,_pile_box(i),false)
	for i in slots.size():
		var actor: Variant = _actors[i]
		var box := _pile_box(i)
		var count: int = actor.deck.size()
		var active := _active(actor)
		if active:
			DeckPiles.ground(self,box,true)
		if _hostile and count > 0 and _game.gauntlet.stone_on_top(actor.deck):
			_piles.show_pile(i,box,0,null,actor.color,active,0.0)
			_draw_stone(Rect2(box.position - Vector2(0,8),CARD))
			continue
		_refresh_cover(i)
		var front: Texture2D = null
		var revealed: MasterPlanCard = _game.revealed_top_plan() if _hostile else null
		if revealed != null and not revealed.art.is_empty() and ResourceLoader.exists(revealed.art):
			front = load(revealed.art)
		_piles.show_pile(i,box,count,front if front != null else covers[i],actor.color,active or i == _hovered,5.0 if _hostile else -3.0 - 2.0 * (i % 2))
		if count == 0:
			var foot := Vector2(box.get_center().x,box.end.y)
			var points := PackedVector2Array([foot+Vector2(-33,-76),foot+Vector2(33,-76),foot+Vector2(38,0),foot+Vector2(-38,0),foot+Vector2(-33,-76)])
			draw_polyline(points,Color(actor.color,0.6),1.5,true)
			draw_string(GlassKit.Art._type(0),foot+Vector2(-38,-32),"LEER",HORIZONTAL_ALIGNMENT_CENTER,76,18,GlassKit.SOFT)


func _draw_over() -> void:
	if solid and _openness > 0.0:
		for i in slots.size():
			var count: int = _actors[i].deck.size()
			if count > 0 and slots[i].visible:
				DeckPiles.number(_over,_pile_box(i),count,_active(_actors[i]))
	if _hovered >= 0:
		var label := count_text(_hovered)
		var w := ceilf(TableStyle.body_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+24
		var left := clampf(slots[_hovered].position.x + CARD.x/2 - w/2,-global_position.x+10,get_viewport_rect().size.x-global_position.x-w-10)
		var bubble := Rect2(left,-48,w,36)
		draw_plate(_over,bubble,TRIM)
		_over.draw_string(TableStyle.body_font,bubble.position+Vector2(0,24),label,HORIZONTAL_ALIGNMENT_CENTER,w,16,Color.WHITE)


## The ground of a handle or a label: glass (WipSettings.GLASS_HUD) or the old dark plate.
static func draw_plate(canvas: CanvasItem, box: Rect2, line: Color) -> void:
	if WipSettings.enabled(WipSettings.GLASS_HUD):
		var points := GlassKey.outline(box.grow(-0.7),8.0)
		canvas.draw_colored_polygon(points,GlassKey.FILL)
		points.append(points[0])
		canvas.draw_polyline(points,GlassKey.LINE if line == TRIM else line,1.5,true)
		return
	var edge := TableStyle.panel(Color("#10223bea"),0,7)
	edge.set_border_width_all(1)
	edge.border_color = line
	canvas.draw_style_box(edge,box)
