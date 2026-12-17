extends RefCounted
## Renders gallery tabs; the selection view owns navigation and texture lifetime.

const SelectionLayout := preload("res://scripts/view/selection_layout.gd")

static func show_page(page: Control, pending: Array[Dictionary], profiles: Dictionary, count: int, load_texture: Callable, actor: Dictionary, tab: int, hero: bool) -> void:
	pending.clear()
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	if hero and tab == 0:
		show_hero_profile(page, pending, profiles, load_texture, actor)
		return
	if hero and tab == 2:
		return
	if not hero and tab == 3 and actor.has("dashboard_back"):
		var has_plans := actor.has("plan_tokens")
		var frame := Rect2(176,0,1100,488) if has_plans else Rect2(46,0,1360,605)
		insert_card(page, pending, load_texture.bind(str(actor.dashboard_back)), frame, actor.setup_text)
		var hint := SelectionLayout.make_label(page, actor.setup_text, 23, Rect2(36,frame.end.y,1380,68),Color.WHITE,TableStyle.body_font)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if has_plans:
			for i in actor.plan_tokens.size():
				insert_card(page, pending, load_texture.bind(str(actor.plan_tokens[i])),Rect2(167+162*i,558,140,140),"Plan %d" % i if i else "Rückseite")
	elif not hero and tab == 2:
		insert_card(page, pending, load_texture.bind(str(actor.dashboard)),Rect2(46,8,1360,640),actor.description)
	elif not hero and tab == 1:
		for i in actor.get("members",[]).size():
			var member: Dictionary = actor.members[i]
			insert_card(page, pending, load_texture.bind(str(member.weak_art)),Rect2((i%3)*490,floori(i/3.0)*360,470,335),str(member.bam))
		for i in actor.threats.size():
			var t: Dictionary = actor.threats[i]
			insert_card(page, pending, load_texture.bind(str(t.art)),Rect2((i%3)*490,floori(i/3.0)*360,470,335),t.name + "\n" + t.text)
	else:
		var cards: Array = HeroState.from_dict(actor,0).deck.cards if hero else VillainState.from_dict(actor,count).deck.cards
		var columns := maxi(6,ceili(cards.size()/2.0))
		var step := 1464.0/columns
		for i in cards.size():
			var card = cards[i]
			var frame := Rect2((i%columns)*step,floori(float(i)/columns)*360,step-16,330)
			insert_card(page, pending, ActionArt.front.bind(card),frame,card.describe())


static func show_hero_profile(page: Control, pending: Array[Dictionary], profiles: Dictionary, load_texture: Callable, actor: Dictionary) -> void:
	var portrait := TableStyle.icon(null,0)
	SelectionLayout.place(page,portrait,Rect2(0,20,400,620))
	var id := str(actor.id)
	var portrait_path := TableStyle.selection_portrait_path(id)
	if not portrait_path.is_empty():
		pending.append({"view": portrait, "loader": load_texture.bind(portrait_path)})
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",HudSkin.panel("panel_dark"))
	SelectionLayout.place(page,panel,Rect2(430,12,1000,670))
	var scroll := ScrollContainer.new()
	SelectionLayout.style_scroll(scroll)
	SelectionLayout.place(panel,scroll,Rect2(28,22,944,625))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",14)
	scroll.add_child(column)
	var profile: Dictionary = profiles.get(id,{})
	for field in ["biography","strategy"]:
		var heading := TableStyle.title("BIOGRAFIE" if field == "biography" else "STRATEGIE",30,HudSkin.PAPER)
		column.add_child(heading)
		var body := Label.new()
		body.text = str(profile.get(field,""))
		body.custom_minimum_size.y = 88
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_override("font",TableStyle.body_font)
		body.add_theme_font_size_override("font_size",23)
		body.add_theme_color_override("font_color",HudSkin.PAPER)
		column.add_child(body)
	var url := str(profile.get("source",""))
	if not url.is_empty():
		var source := LinkButton.new()
		source.text = "Quelle: CMON United Wiki (Fandom) · deutsche Zusammenfassung"
		source.add_theme_color_override("font_color",HudSkin.PAPER)
		source.pressed.connect(func(): OS.shell_open(url))
		column.add_child(source)
		var credit := Label.new()
		credit.text = "Wiki-Beiträge: CC BY-SA, soweit nicht anders angegeben."
		credit.add_theme_color_override("font_color",HudSkin.PAPER)
		column.add_child(credit)


static func insert_card(page: Control, pending: Array[Dictionary], loader: Callable, rect: Rect2, hint: String) -> void:
	var view := TableStyle.icon(null,0)
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = hint
	SelectionLayout.place(page,view,rect)
	pending.append({"view": view, "loader": loader})
