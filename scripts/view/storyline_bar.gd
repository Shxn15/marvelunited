class_name StorylineBar
extends Control
## History only creates the cards that fit. Moving through it never changes the game.

signal preview(strip: StoryStrip, active: bool)

static var studio_profile := preload("res://design/studio.tres")
const FIRST_X := 296
const STEP := 181
const RIGHT_WIDTH := 508
const DESIGN_WIDTH := 1920
const HEIGHT := 105

var cards := Control.new()
var settings := Button.new()
var log_button := Button.new()
var plot: Label
var portrait: HudSkin.Portrait
## WIP: points until the villain plays, below the storyline label.
var countdown := VillainCountdown.new()
## The right end, with the villain, his cards and the buttons.
var status: Control
## Optional button between the history and the villain status (e.g. the training room).
var extra: Control
var _prev := TextureButton.new()
var _next := TextureButton.new()
var _number: Label
var _mark: TextureRect
var _actor_title: Label
var _life: Label
var _deck: Label
var _game: GameController
var _shown: Array = []
var _first := 0
var _slots := 6
var _revealing := false
## WIP play animation: number of the card still flying in; hidden until it lands.
var landing := 0
## The last new card has pushed a full row on by one place.
var _pushed := false
var _title: Label
var _plan_title: Label
var _life_icon: TextureRect
var _plan_icon: TextureRect
## Parts only the old rail has.
var classic_parts: Array[Control] = []
## WIP: the look in glass, null for the old rail.
var glass: BarGlass


func build(game: GameController) -> void:
	_game = game
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	anchor_right = 1.0
	offset_bottom = HEIGHT
	mouse_force_pass_scroll_events = false
	classic_parts.append(HudSkin.picture(self,preload("res://assets/gui/brand_logo.png"),Rect2(11,8,113,73)))
	_title = HudSkin.label(self,"TRAINING" if game.training_mode() else "STORYLINE",Rect2(152,17,105,34),24)
	_number = HudSkin.label(self,"",Rect2(152,47,105,25),17,Color("#8bd9ff"))
	_mark = HudSkin.mark(self,Vector2(231,56),Color("#337abb"))
	classic_parts.append(_mark)
	countdown.position = Vector2(153,71)
	countdown.size = Vector2(104,15)
	add_child(countdown)
	_nav(_prev,"prev","Ältere Karten",-1)
	_nav(_next,"next","Neuere Karten",1)
	cards.position = Vector2(FIRST_X,7)
	cards.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(cards)
	status = Control.new()
	status.anchor_left = 1.0
	status.anchor_right = 1.0
	status.offset_left = -RIGHT_WIDTH
	status.offset_bottom = 94
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	_build_status(status,game.villain)
	_build_buttons(status)
	resized.connect(_layout)
	restyle()


## The rail of WipSettings.GLASS_HUD or the old one, also in the middle of a match.
func restyle() -> void:
	var wanted := WipSettings.enabled(WipSettings.GLASS_HUD)
	if wanted and glass == null:
		glass = BarGlass.new(self)
		glass.dress()
	elif not wanted and glass != null:
		glass.undress()
		glass = null
		# Its texts are written anew with the next refresh.
		_number.text = ""
	status.offset_left = -_right_width()
	_layout()
	if not _shown.is_empty():
		_rebuild()


func _right_width() -> float:
	return BarGlass.RIGHT if glass != null else float(RIGHT_WIDTH)


func _draw() -> void:
	if glass != null:
		return
	# Leave both ends at native size. Extra width belongs to history.
	var tex := HudSkin.art("hud_rail")
	var left := 252
	var centre := size.x - left - RIGHT_WIDTH
	var native_centre := DESIGN_WIDTH - left - RIGHT_WIDTH
	draw_texture_rect_region(tex,Rect2(0,0,left,HEIGHT),Rect2(0,0,left*2,HEIGHT*2))
	draw_texture_rect_region(tex,Rect2(left,0,centre,HEIGHT),Rect2(left*2,0,native_centre*2,HEIGHT*2))
	draw_texture_rect_region(tex,Rect2(left+centre,0,RIGHT_WIDTH,HEIGHT),
		Rect2((left+native_centre)*2,0,RIGHT_WIDTH*2,HEIGHT*2))


func _build_status(parent: Control, villain: VillainState) -> void:
	portrait = HudSkin.Portrait.new(villain.id,true)
	portrait.position = Vector2(21,10)
	portrait.scale = Vector2.ONE * 0.958
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(portrait)
	var extended := villain.plot_max > 0 or villain.protected_by_location_crises or villain.ko_limit > 0 \
		or villain.behaviour.has_hud_counter()
	_actor_title = HudSkin.label(parent,villain.name.to_upper(),Rect2(104,9 if extended else 16,85,27),TableStyle.fit(villain.name.to_upper(),HudSkin.heading,20,85),Color("#ffb6a2"))
	_life_icon = HudSkin.picture(parent,preload("res://assets/gui/horsemen/sigil.svg") if _game.riders or _game.prelude else HudSkin.art("life"),Rect2(102,35 if extended else 45,29,26))
	_life = HudSkin.label(parent,"",Rect2(136,30 if extended else 39,51,34),26)
	plot = HudSkin.label(parent,"",Rect2(96,61,92,21),15,TableStyle.GOLD)
	if villain.protected_by_location_crises:
		plot.add_theme_font_override("font",HudSkin.count_font)
	_plan_title = HudSkin.label(parent,"MASTERPLAN",Rect2(201,15,104,26),18,Color("#a9d8fc"))
	_plan_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plan_icon = HudSkin.picture(parent,HudSkin.art("masterplan"),Rect2(205,39,30,34))
	_deck = HudSkin.label(parent,"",Rect2(243,39,65,34),26)
	_deck.mouse_filter = Control.MOUSE_FILTER_STOP
	_deck.tooltip_text = "Verbleibende Masterplankarten / Gesamtzahl"


func _build_buttons(parent: Control) -> void:
	log_button.text = "PROTOKOLL"
	log_button.toggle_mode = true
	log_button.position = Vector2(328,23)
	log_button.size = Vector2(116,51)
	parent.add_child(log_button)
	settings.flat = false
	settings.tooltip_text = "Menü: Speichern, Neustart, Einstellungen (Esc)"
	skin_buttons()
	settings.position = Vector2(452,23)
	settings.size = Vector2(51,51)
	parent.add_child(settings)


func skin_buttons() -> void:
	HudSkin.button(log_button,"log_icon",17,HudSkin.INK)
	HudSkin.button(settings,"gear",17)


func _nav(btn: TextureButton, key: String, hint: String, step: int) -> void:
	var prefix := "history_" + key + "_"
	btn.texture_normal = HudSkin.art(prefix+"normal")
	btn.texture_hover = HudSkin.art(prefix+"hover")
	btn.texture_pressed = HudSkin.art(prefix+"pressed")
	btn.texture_disabled = HudSkin.art(prefix+"disabled")
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.size = Vector2(25,60)
	btn.tooltip_text = hint
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(page.bind(step))
	add_child(btn)


## Places `button` at the right end of the history; the history makes room for it.
func add_extra(button: Control) -> void:
	extra = button
	add_child(button)
	_layout()


func _layout() -> void:
	var reserved := extra.size.x + 14 if extra != null else 0.0
	if extra != null:
		extra.position = Vector2(size.x-_right_width()-extra.size.x-8,(HEIGHT-10-extra.size.y)*0.5)
	var capacity := 1
	if glass != null:
		glass.layout(reserved)
		capacity = maxi(1,floori((_next.position.x+4.0-BarGlass.FIRST_X+STEP-StoryStrip.CARD.x)/STEP))
	else:
		cards.position = Vector2(FIRST_X,7)
		_prev.position = Vector2(261,17)
		_next.position = Vector2(size.x-RIGHT_WIDTH-30-reserved,17)
		capacity = maxi(1,floori((_next.position.x-FIRST_X)/STEP))
	cards.size = Vector2(capacity*STEP-10,79)
	if capacity != _slots:
		var tail := _first + _slots >= _shown.size()
		_slots = capacity
		_first = maxi(0,_shown.size()-_slots) if tail else mini(_first,maxi(0,_shown.size()-_slots))
		_rebuild()
	queue_redraw()


func refresh(summary: Dictionary) -> void:
	if _game.prelude and portrait.actor_id != _game.villain.texture:
		portrait.actor_id = _game.villain.texture
		portrait.photo = load(_game.villain.texture)
		portrait.queue_redraw()
		_actor_title.text = _game.villain.name.to_upper()
		_actor_title.add_theme_font_size_override("font_size",TableStyle.fit(_actor_title.text,HudSkin.heading,20,85))
	if _game.sentinels and not _game.sentinels.challenge:
		var actor := "sentinels" if _game.hunting() else _game.villain.id
		if portrait.actor_id != actor:
			portrait.actor_id = actor
			portrait.photo = TableStyle.portrait(actor)
			portrait.queue_redraw()
		_actor_title.text = "SENTINELS" if _game.hunting() else _game.villain.name.to_upper()
		_actor_title.add_theme_font_size_override("font_size",TableStyle.fit(_actor_title.text,HudSkin.heading,20,85))
		_deck.tooltip_text = "Nimrod wartet auf den letzten Sentinel." if _game.hunting() else "Verbleibende Masterplankarten / Gesamtzahl"
	portrait.tooltip_text = summary.overview
	_life.text = summary.life
	_deck.text = summary.master_count
	plot.text = summary.plot
	plot.visible = not plot.text.is_empty()
	countdown.refresh(_game)
	_refresh_history()
	if glass != null:
		glass.refresh()


func _refresh_history() -> void:
	var current := _game.storyline.map(func(e):
		return [e.card, e.get("facedown", false), e.get("covered", []).size()])
	if _shown == current and not _number.text.is_empty():
		return
	_shown = current
	_mark.visible = current.size() < 100 and glass == null
	_number.text = "%02d KARTEN" % current.size() if current.size() != 1 else "01 KARTE"
	var before := _first
	_first = maxi(0,current.size()-_slots)
	_pushed = _first == before + 1
	_rebuild()


func page(delta: int) -> void:
	if _revealing:
		return
	var target := clampi(_first+delta,0,maxi(0,_shown.size()-_slots))
	if target != _first:
		var turned := target - _first
		_first = target
		_rebuild()
		if glass != null:
			glass.turn_page(turned)
			return
		for strip: StoryStrip in cards.get_children():
			var slide := strip.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			slide.tween_property(strip, "position:x", strip.position.x, 0.15).from(strip.position.x + signi(delta) * 17)
			slide.tween_property(strip, "modulate:a", strip.modulate.a, 0.13).from(0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_LEFT]:
			page(-1)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT]:
			page(1)
			accept_event()


func _rebuild() -> void:
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for i in range(_first,mini(_first+_slots,_shown.size())):
		var strip := StoryStrip.new()
		strip.position = Vector2((i-_first)*STEP,0)
		strip.setup(_game.storyline[i],_game.villain,i+1,i==_shown.size()-1)
		if strip.number == landing:
			strip.modulate.a = 0.0
		if not strip._hidden:
			strip.mouse_entered.connect(preview.emit.bind(strip, true))
			strip.mouse_exited.connect(preview.emit.bind(strip, false))
			strip.tree_exiting.connect(preview.emit.bind(strip, false))
		cards.add_child(strip)
	if glass != null:
		glass.rebuild()
	_update_navigation()


func strip_numbered(number: int) -> StoryStrip:
	for child in cards.get_children():
		if child is StoryStrip and child.number == number:
			return child
	return null


## The card with this number is still flying in: keep it invisible until land().
func hold(number: int) -> void:
	landing = number
	var target := strip_numbered(number)
	if target != null:
		target.modulate.a = 0.0


func land(number: int) -> void:
	if landing != number:
		return
	landing = 0
	var target := strip_numbered(number)
	if target == null:
		return
	target.modulate.a = 1.0
	if WipSettings.enabled(WipSettings.STORY_PLAY):
		return
	target.pivot_offset = target.size * 0.5
	target.scale = Vector2.ONE * 1.14
	target.create_tween().tween_property(target,"scale",Vector2.ONE,0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A full row moves up in sight instead of jumping, while the new card is on its way.
func make_room() -> void:
	if not _pushed:
		return
	for strip: StoryStrip in cards.get_children():
		strip.position.x = _place_of(strip).x + STEP
		strip.create_tween().tween_property(strip,"position:x",_place_of(strip).x,0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _place_of(strip: StoryStrip) -> Vector2:
	return Vector2((strip.number-1-_first)*STEP,0)


## The card with this number has hit the rail: it is pressed down, and the cards beside it
## jump, the nearest first and highest. All of them end exactly where they lay.
func jolt(number: int) -> void:
	var length: float = studio_profile.nachbarn_ruckeln_dauer
	for strip: StoryStrip in cards.get_children():
		var away := number - strip.number
		strip.pivot_offset = StoryStrip.CARD * 0.5
		var tween := strip.create_tween().set_parallel()
		if away == 0:
			strip.scale = Vector2.ONE * 0.95
			tween.tween_property(strip,"scale",Vector2.ONE,length*0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			continue
		var share := pow(0.6,absi(away)-1)
		var hop := Vector2(-signf(away),-0.7) * studio_profile.nachbarn_ruckeln * share
		tween.tween_method(_hop.bind(strip,_place_of(strip),hop),0.0,1.0,length).set_delay(length*0.1*(absi(away)-1))


## One frame of a jump: up quickly, down, and a small swing the other way.
func _hop(t: float, strip: StoryStrip, rest: Vector2, hop: Vector2) -> void:
	var swing := sin(minf(t * 1.4, 1.0) * PI) if t < 0.714 else -0.25 * sin((t - 0.714) / 0.286 * PI)
	strip.position = rest + hop * swing
	strip.rotation = deg_to_rad(-hop.x * 0.35) * swing


func set_revealing(active: bool) -> void:
	_revealing = active
	if active and _first+_slots < _shown.size():
		_first = _shown.size()-_slots
		_rebuild()
	else:
		_update_navigation()


func _update_navigation() -> void:
	_prev.disabled = _revealing or _first == 0
	_next.disabled = _revealing or _first+_slots >= _shown.size()
	if cards.get_child_count() > 0:
		cards.get_child(-1).visible = not _revealing


## A swap can target a card outside the current history page.
func reveal_number(number: int) -> StoryStrip:
	if number > 0 and number <= _shown.size() and strip_numbered(number) == null:
		_first = clampi(number - 1 - floori(_slots * 0.5), 0, maxi(0, _shown.size() - _slots))
		_rebuild()
	return strip_numbered(number)


func show_health(value: int) -> void:
	_life.text = "%d/%d" % [value, _game.villain.max_health]
