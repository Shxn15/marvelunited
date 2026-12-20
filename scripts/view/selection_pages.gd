class_name SelectionPages
extends HeroRoster
## The two pages of the selection: shared sky and dice button, the villain page with
## its footer and roster, and switching between the pages. The hero page, header,
## shortcuts and launch live in hero_selection.gd, which extends this layer.
const Rail := preload("res://scripts/view/draft_rail.gd")
const MenuFlow := preload("res://scripts/view/menu/menu_flow.gd")
var _skylines: Array[TextureRect] = []


## Built by hero_selection.gd.
func _build_header(_page: Control, _foe: bool) -> void:
	pass


## Built by hero_selection.gd.
func _shortcuts(_page: Control, _foe: bool) -> void:
	pass


## Starts the match; hero_selection.gd.
func _launch() -> void:
	pass


## Starts the training room; hero_selection.gd.
func _launch_training() -> void:
	pass


func _fit_sky() -> void:
	# Both steps fill the viewport, including the margins on ultrawide displays.
	var viewport_size := get_viewport().get_visible_rect().size
	for skyline in _skylines:
		skyline.size = viewport_size
		skyline.position = (_hero_page.size - viewport_size) * 0.5


func _build_sky(page: Control, foe: bool) -> void:
	var skyline := TextureRect.new()
	skyline.texture = preload("res://assets/gui/selection/skyline.webp")
	skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skyline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	skyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if foe:
		var red := ShaderMaterial.new()
		red.shader = preload("res://scripts/view/villain_skyline.gdshader")
		skyline.material = red
	else:
		skyline.modulate = Color("#d0dff4")
	page.add_child(skyline)
	_skylines.append(skyline)
	_build_header(page,foe)


func _dice_button(page: Control, foe: bool) -> Button:
	var caption := "      ZUFÄLLIGER SCHURKE" if foe else "      ZUFÄLLIGER HELD"
	var button := Draft.button(page,caption,Rect2(40,669,288,51),19,"ruby" if foe else "")
	button.draw.connect(func() -> void:
		var color := Draft.PALE if button.disabled else Draft.INK if button.is_pressed() else Draft.WHITE
		var x := 48 if foe else 62
		button.draw_style_box(Draft.panel(Color.TRANSPARENT,color,4),Rect2(x,14,20,20))
		for j in 3:
			button.draw_circle(Vector2(x+5+j*5,19+j*5),1.6,color))
	return button


func _build_foe_page() -> void:
	_build_sky(_foe_page,true)
	Draft.label(_foe_page,"DEIN TEAM",Rect2(40,89,202,42),34,Draft.WHITE,Draft.title)
	Draft.label(_foe_page,"BEREIT",Rect2(237,94,91,35),23,Draft.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Draft.label(_foe_page,"Reihenfolge der Spielzüge",Rect2(41,129,285,22),14,Draft.ROSE,Draft.body)
	_locations_button = Draft.button(_foe_page,"ORTE",Rect2(40,162,288,46),19,"ruby")
	_locations_button.tooltip_text = "Orte für den zufälligen Spielaufbau ein- und ausschalten"
	_locations_button.pressed.connect(_open_location_pool)
	for i in 4:
		var slot := TeamSlot.new()
		SelectionLayout.place(_foe_page,slot,Rect2(40,222+i*110,288,100))
		slot.review = true
		slot.setup(i+1)
		slot.preview_requested.connect(func(id: String) -> void:
			_show_hero_page()
			_preview_hero(id))
		_review_slots.append(slot)
	_foe_random = _dice_button(_foe_page,true)
	_foe_random.tooltip_text = "Zufälliger Schurke aus den aktuellen Suchergebnissen"
	_foe_random.pressed.connect(_choose_random_foe)
	_training = Draft.button(_foe_page,"TRAININGSRAUM",Rect2(40,731,288,51),19,"ruby")
	_training.pressed.connect(_launch_training)
	_foe_profile = FoeProfile.new()
	SelectionLayout.place(_foe_page,_foe_profile,Rect2(356,92,708,704))
	_foe_profile.build()
	_foe_profile.action.pressed.connect(func() -> void: _choose_villain(_preview_id))
	_foe_profile.cards.pressed.connect(func() -> void: _open_gallery(_preview_id))
	_foe_profile.favorite.pressed.connect(func() -> void: _favorite("villain",_preview_id))
	_build_foe_footer()
	_build_foe_roster()


func _build_foe_footer() -> void:
	Draft.box(_foe_page,Rect2(-2,811,1604,90),Color("#190811f5"),Color("#bd4b5788"),0)
	_back = SelectionLayout.make_button(_foe_page,"‹  HELDEN",Rect2(40,829,171,54),"ice",20)
	_back.pressed.connect(_show_hero_page)
	_shortcuts(_foe_page,true)
	_foe_name = Draft.label(_foe_page,"",Rect2(854,823,342,36),26,Draft.GOLD,Draft.title)
	_foe_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_foe_health = Draft.label(_foe_page,"",Rect2(854,860,342,25),15,Draft.ROSE)
	_foe_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_play = SelectionLayout.make_button(_foe_page,"",Rect2(1216,820,348,73),"ruby",31)
	_play.pressed.connect(_launch)
	_play_title = Draft.label(_play,"SPIELEN",Rect2(32,3,247,40),31,Draft.WHITE,Draft.title)
	_play_target = Draft.label(_play,"",Rect2(33,38,245,21),15)
	_play.draw.connect(func() -> void:
		_play.draw_polyline(PackedVector2Array([Vector2(291,24),Vector2(302,34),Vector2(291,44)]),Draft.WHITE,4,true))


func _build_foe_roster() -> void:
	var rail := Rail.new()
	SelectionLayout.place(_foe_page,rail,Rect2(1092,92,468,704))
	rail.build(true)
	_foe_status = rail.status
	_foe_search = rail.search
	_foe_filter = rail.filter_button
	_foe_all = rail.reset
	_foe_favorites = rail.favorites
	_foe_all.pressed.connect(_reset_foe_filters)
	var packs: Array = []
	for actor: Dictionary in _db.villains.values():
		var pack := RosterCatalog.expansion(actor)
		if not actor.get("campaign_only",false) and pack not in packs:
			packs.append(pack)
	packs.sort()
	_foe_panel = rail.build_foe_filters(packs,_foe_chips,_apply_foe_filters)
	_foe_pack = rail.pack_filter
	_foe_sort = rail.sort_filter
	_foe_ids = _filtered_foes()
	_foe_scroll = rail.scroll
	_foe_content = rail.content
	_foe_content.custom_minimum_size = _grid_size(_foe_ids.size())
	_foe_empty = rail.empty
	_foe_empty.visible = _foe_ids.is_empty()
	rail.move_child(_foe_panel,-1)


func _show_foe_page() -> void:
	if _launching or _gallery or _selected.size() != _count:
		return
	if MenuFlow.return_team(self):
		return
	_choosing_foe = true
	if _mode in ["score","prelude","survival"]:
		_play.disabled = false
		_launch()
		if not _launching:
			_choosing_foe = false
		return
	_preview_id = _villain
	_hero_page.hide()
	_foe_page.show()
	_filter_button.button_pressed = false
	_refresh_visible_foes()
	_refresh()
	_back.grab_focus()


func _show_hero_page() -> void:
	if _launching or _gallery:
		return
	_choosing_foe = false
	_foe_filter.button_pressed = false
	_foe_page.hide()
	_hero_page.show()
	_refresh_visible_heroes()
	_refresh()
	_next.grab_focus()
