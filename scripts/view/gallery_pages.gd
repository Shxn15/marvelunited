extends RefCounted
## Renders gallery tabs; the selection view owns navigation and texture lifetime.

const SelectionLayout := preload("res://scripts/view/selection_layout.gd")
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const TiltCard := preload("res://scripts/view/gallery/tilt_card.gd")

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
	if hero and tab == 3 and actor.has("team_card"):
		var path := "res://assets/textures/teams/%s.png" % actor.team_card
		var text := "Führe die Aktionen der ausliegenden Marker aus. Lege danach den auf deiner Teamwork-Karte gezeigten Marker dazu."
		insert_card(page, pending, load_texture.bind(path), Rect2(284, 0, 884, 625), "Teamwork\n" + text)
		Kit.body(page, text, Rect2(45, 644, 1362, 55), 19, Kit.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	if not hero and tab == 3 and actor.has("dashboard_back"):
		var has_plans := actor.has("plan_tokens")
		var frame := Rect2(176,0,1100,488) if has_plans else Rect2(46,0,1360,605)
		if actor.has("doombot_supply"):
			frame = Rect2(10, 52, 1100, 488)
			var rule := "Doombots zählen als Handlanger. Ist der Vorrat leer, nimm einen normalen Handlanger."
			insert_card(page, pending, load_texture.bind("res://assets/textures/tokens/doombot.svg"),
				Rect2(1140, 80, 255, 255), "Doombots\n" + rule)
			Kit.heading(page, "%d DOOMBOTS" % int(actor.doombot_supply), Vector2(1140, 356), 290, Kit.GOLD)
			Kit.body(page, rule, Rect2(1140, 398, 285, 148), 18, Kit.WHITE)
			Kit.body(page, "Die sechs Aktionsmarker unter „Super Villain“ gelten nur für diese Spielvariante.", Rect2(36, 613, 1380, 56), 17, Kit.PALE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		insert_card(page, pending, load_texture.bind(str(actor.dashboard_back)), frame, actor.setup_text)
		var hint := Kit.body(page, actor.setup_text, Rect2(36,frame.end.y + 8,1380,60), 19, Kit.WHITE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if has_plans:
			for i in actor.plan_tokens.size():
				insert_card(page, pending, load_texture.bind(str(actor.plan_tokens[i])),Rect2(167+162*i,558,140,140),"Plan %d" % i if i else "Rückseite")
	elif not hero and tab == 2:
		if actor.get("mode") == "days_of_future_past":
			var board := preload("res://scripts/view/sentinels/print.gd").flat_dashboard(load_texture.call(actor.dashboard))
			page.add_child(board)
			board.position = Vector2(726,332)
			board.scale = Vector2.ONE * 0.83
			Kit.body(page,actor.description,Rect2(42,655,1368,60),18,Kit.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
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
			insert_card(page, pending, ActionArt.front.bind(card),frame,card.describe(),card)


## Portrait and the facts from the data: team, set, season and the deck at a glance.
static func show_hero_profile(page: Control, _pending: Array[Dictionary], _profiles: Dictionary, _load_texture: Callable, actor: Dictionary) -> void:
	var id := str(actor.id)
	var art := Kit.Portrait.new()
	art.path = TableStyle.selection_portrait_path(id, false)
	SelectionLayout.place(page, art, Rect2(10, 10, 430, 560))
	var box := Kit.box(page, Rect2(476, 10, 976, 560), Color("#062a33e8"), Color(Kit.Draft.TEAL, 0.55), 16)
	Kit.label(box, str(actor.name).to_upper(), Rect2(30, 18, 900, 70), 58, Kit.WHITE, Kit.Draft.title)
	var facts := [["TEAM", ", ".join(RosterCatalog.teams(actor))], ["SET", RosterCatalog.expansion(actor)], ["SEASON", RosterCatalog.season(actor)]]
	for i in facts.size():
		var chip := Kit.box(box, Rect2(30 + i * 306, 100, 294, 70), Color("#03161ce6"), Color(Kit.Draft.TEAL, 0.4), 10)
		Kit.label(chip, facts[i][0], Rect2(16, 6, 260, 24), 15, Kit.Draft.TEAL)
		var value := Kit.label(chip, str(facts[i][1]).to_upper(), Rect2(16, 30, 266, 34), 24, Kit.WHITE)
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var cards: Array = HeroState.from_dict(actor, 0).deck.cards
	Kit.heading(box, "SYMBOLE IM DECK · %d KARTEN" % cards.size(), Vector2(30, 196), 600, Kit.WHITE)
	var counts := {}
	var specials: Array = []
	for card in cards:
		for symbol in card.symbols:
			counts[symbol] = int(counts.get(symbol, 0)) + 1
		if card.has_special():
			specials.append(card.name)
	var most := 1
	for symbol in counts:
		most = maxi(most, counts[symbol])
	var order: Array = Sym.ALL.duplicate()
	for i in order.size():
		var symbol: String = order[i]
		var y := 246 + i * 62
		HudSkin.picture(box, ActionArt.ICONS[symbol], Rect2(30, y - 2, 42, 42))
		Kit.label(box, str(Sym.LABELS[symbol]).to_upper(), Rect2(80, y + 2, 180, 34), 24, Kit.WHITE)
		Kit.bar(box, Rect2(270, y + 10, 540, 18), float(counts.get(symbol, 0)) / most, ActionArt.COLORS[symbol], 0.1 + i * 0.08)
		Kit.label(box, str(counts.get(symbol, 0)), Rect2(836, y - 2, 60, 38), 32, Kit.GOLD)
	Kit.heading(box, "SPEZIALKARTEN", Vector2(30, 480), 600, Kit.WHITE)
	Kit.body(box, "  ·  ".join(specials) if not specials.is_empty() else "Keine", Rect2(32, 514, 910, 40), 20, Kit.WHITE)
	for node: Control in [art, box]:
		Kit.appear(node, 0.05 if node == art else 0.12)


## One card that tilts under the pointer. Special cards (card given) show their
## text in the gallery's reader; other pictures show `hint` there.
static func insert_card(page: Control, pending: Array[Dictionary], loader: Callable, rect: Rect2, hint: String, card: Variant = null) -> void:
	var view := TiltCard.new()
	if card != null:
		if card.has_method("has_special") and card.has_special() or card is MasterPlanCard:
			view.title = str(card.name)
			view.text = str(card.special_text)
	else:
		var lines := hint.split("\n", true, 1)
		view.title = lines[0] if lines.size() > 1 else ""
		view.text = lines[1] if lines.size() > 1 else hint
	SelectionLayout.place(page,view,rect)
	pending.append({"view": view, "loader": loader})
