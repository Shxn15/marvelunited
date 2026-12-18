extends Panel
## The two rosters share geometry, search behavior and the same scrolling window.
const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")

var status: Label
var search: LineEdit
var filter_button: Button
var reset: Button
var favorites: Button
var scroll := ScrollContainer.new()
var content := Control.new()
var empty: Label
var pack_filter: OptionButton
var sort_filter: OptionButton


func build(foe: bool) -> void:
	var bg := Color("#1c0812ee") if foe else Color("#040f20e8")
	var rim := Draft.RUBY_RIM if foe else Color("#3c6789")
	var pale := Draft.ROSE if foe else Draft.PALE
	var skin := "ruby" if foe else ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",Draft.panel(bg,rim,22))
	Draft.label(self,"SCHURKEN" if foe else "HELDEN",Rect2(17,12,112 if foe else 100,42),30,Draft.WHITE,Draft.title)
	status = Draft.label(self,"",Rect2(135 if foe else 116,17,56 if foe else 75,31),17,pale,Draft.bold,true)
	status.add_theme_stylebox_override("normal",Draft.panel(Color("#621c2a") if foe else Color("#193b59"),Color.TRANSPARENT,5))
	search = Layout.make_search_box(self,"Name suchen …",Rect2(200,13,170,42))
	search.add_theme_font_override("font",Draft.body)
	search.add_theme_font_size_override("font_size",14)
	search.add_theme_color_override("font_placeholder_color",pale)
	var field := Draft.panel(Draft.WINE if foe else Color("#061528"),Draft.RUBY_RIM if foe else Draft.RIM,8)
	field.set_content_margin_all(9)
	field.content_margin_left = 33
	search.draw.connect(func() -> void:
		search.draw_arc(Vector2(15,18),6,0,TAU,20,pale,1.8,true)
		search.draw_line(Vector2(19,22),Vector2(25,28),pale,2.0,true))
	search.add_theme_stylebox_override("normal",field)
	search.add_theme_stylebox_override("focus",Draft.panel(Color.TRANSPARENT,Draft.GOLD,8))
	filter_button = Draft.button(self,"FILTER",Rect2(377,13,79,44),16,skin)
	reset = Draft.button(self,"ALLE",Rect2(14,65,58,38),15,skin)
	favorites = Draft.button(self,"FAVORITEN",Rect2(78,65,95,38),15,skin)
	for button in [filter_button,reset,favorites]:
		button.toggle_mode = true
	Layout.style_scroll(scroll)
	scroll.follow_focus = true
	Layout.place(self,scroll,Rect2(8,110,451,574))
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(content)
	empty = Draft.label(self,"Keine passenden Schurken" if foe else "Keine passenden Helden",Rect2(20,303,430,45),22,pale,Draft.body,true)
	empty.hide()


func build_foe_filters(packs: Array, chips: Dictionary, apply: Callable) -> Panel:
	var panel := Draft.box(self,Rect2(65,62,392,248),Color("#290b16"),Draft.RUBY_RIM,16)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.hide()
	filter_button.toggled.connect(panel.set_visible)
	Draft.label(panel,"SET",Rect2(20,12,343,23),16,Draft.ROSE)
	Draft.label(panel,"SORTIERUNG",Rect2(20,90,343,23),16,Draft.ROSE)
	pack_filter = Layout.make_option(panel,Rect2(18,39,356,42),"Alle Sets",packs)
	sort_filter = Layout.make_option(panel,Rect2(18,117,356,42),"Standard",["A–Z","Z–A","Favoriten zuerst"])
	for option: OptionButton in [pack_filter,sort_filter]:
		Draft.style(option,17,"ruby")
		option.add_theme_constant_override("h_separation",10)
		option.item_selected.connect(func(_index: int) -> void: apply.call())
	Draft.button(panel,"ZURÜCKSETZEN",Rect2(18,178,171,46),16,"ruby").pressed.connect(func() -> void: reset.pressed.emit())
	Draft.button(panel,"FERTIG",Rect2(199,178,175,46),16,"gold").pressed.connect(func() -> void: filter_button.button_pressed = false)
	var x := 179
	# Keep quick access to the large sets as single-enemy packs are added.
	var shortcuts := packs.duplicate()
	shortcuts.sort_custom(func(a: String, b: String) -> bool:
		var order := ["Return of the Sinister Six", "The Infinity Gauntlet"]
		return order.has(a) and (not order.has(b) or order.find(a) < order.find(b)))
	for tag: String in shortcuts:
		if tag == "Nicht zugeordnet" or x > 367:
			continue
		var short := tag.trim_prefix("The Infinity ").trim_prefix("Return of the ").to_upper()
		short = str({"ENTER THE SPIDER-VERSE":"SPIDER-VERSE", "GUARDIANS OF THE GALAXY REMIX":"GUARDIANS"}.get(short,short))
		var chip := Draft.button(self,short,Rect2(x,65,88,38),TableStyle.fit(short,Draft.bold,15,80),"ruby")
		chip.tooltip_text = "Einzelgegner aus dem Set „%s“ anzeigen" % tag
		chip.toggle_mode = true
		chips[tag] = chip
		chip.pressed.connect(func() -> void:
			pack_filter.select(packs.find(tag)+1 if chip.button_pressed else 0)
			apply.call())
		x += 94
	return panel
