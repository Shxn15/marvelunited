extends Control
## Draft changes locally. Esc discards the draft, even after resetting all rules.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const Rules := preload("res://scripts/core/match_challenges.gd")
const DECK := ["Alle Karten bleiben im Deck.", "Entfernt die Karte mit einem Joker.", "Entfernt die Karte mit zwei Jokern.", "Entfernt beide Jokerkarten."]
const MODULES := [
	["plan_b", "PLAN B", "GUARDIANS OF THE GALAXY REMIX", "Nur mit den drei Basismissionen. Besiegt 12 Handlanger, rettet 12 Zivilisten und beseitigt 6 Bedrohungen. Ihr gewinnt sofort oder besiegt wie gewohnt den Schurken.", ["thug", "civilian", "threat"]],
	["endangered_locations", "GEFÄHRDETE ORTE", "RISE OF THE BLACK PANTHER", "Jeder Held wählt zu Beginn einen eigenen Ort. Bei einem Überlauf dort erleidet der zugehörige Held 1 Schaden, egal wo er gerade steht. Gleiche Nummern verbinden Held und Ort.", ["risk1", "risk2", "risk3", "risk4"]],
	["secret_identity", "GEHEIMIDENTITÄT", "ENTER THE SPIDER-VERSE", "Ein Journalist sieht deine Aktion? Du erhältst 1 Foto pro Zug, außer bei Bewegung. Mit einer Heldentat versetzt du ihn an einen Nachbarort. Bei 3 Fotos erleidest du 1 Schaden und spielst die nächste Karte verdeckt.", ["journalist", "exposure"]],
	["deadpool_chaos", "DEADPOOL-CHAOS", "DEADPOOL", "Endet dein Zug bei Deadpool, zieht ihr vor dem Ortseffekt eine Chaoskarte. Beim Schurken gilt das nach der Bewegung und dem Ankunftseffekt. Erst zieht Deadpool weiter, dann wirkt die Karte.", []],
	["equipment", "AUSRÜSTUNG", "SPIDER-GEDDON", "Peni Parker, Scarlet Spider, Spider-Punk und Superior Spider-Man tauschen ihre Karte mit 2 Jokern gegen Ausrüstung. Benutzte Karten liegen verdeckt, 1 Aktionsmarker lädt sie auf.", ["equipment"]],
	["solo", "S.H.I.E.L.D. SOLO", "OFFIZIELLER SOLOMODUS", "Ein Spieler führt drei Helden: ein gemeinsames Deck, fünf Karten Starthand, jede Runde die Karte eines beliebigen Helden. Wird ein Held K.O., ist die Partie verloren.", ["crisis"]]
]
var _hunters: Array[Button] = []
const LIMITS := [0, 9, 6]
var _takeover: Array[Button] = []
var _takeover_print: Button
var _read: Button
var _draft: Dictionary
var _items: Dictionary = {}
var _canvas: Control
var _preview: Control
var _accept: Callable


static func summary(settings: Dictionary) -> String:
	var index := maxi(0, Rules.LEVELS.find(settings.get("difficulty", "standard")))
	var count := 1 if int(settings.get("sentinel", 0)) > 0 else 0
	if int(settings.get("takeover", 0)) in [6, 9]:
		count += 1
	for entry in MODULES:
		if settings.get(entry[0], false):
			count += 1
	return "%s   /   %s" % [Rules.TITLES[index], "Keine Zusatzregeln" if count == 0 else "%d Zusatzregel%s aktiv" % [count, "" if count == 1 else "n"]]


## `friends`: for an online lobby, where nobody plays alone and the team is chosen elsewhere.
func setup(settings: Dictionary, accept: Callable, friends := false) -> void:
	name = "ChallengeScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_draft = settings.duplicate(true)
	_accept = accept
	MenuSky.add(self)
	_canvas = Layout.make_canvas(self)
	Kit.label(_canvas, "HERAUSFORDERUNGEN", Rect2(70, 32, 1020, 76), 64, Kit.WHITE, Kit.Draft.title)
	Kit.heading(_canvas, "01    SCHWIERIGKEIT   /   PRO HELDENDECK", Vector2(76, 134), 850)
	for i in Rules.LEVELS.size():
		var card := _card(Rules.LEVELS[i], Rect2(74 + i * 365, 181, 352, 128), i)
		Kit.label(card, str(Rules.TITLES[i]).to_upper(), Rect2(24, 17, 222, 44), 33, Kit.WHITE, Kit.Draft.title)
		Kit.body(card, DECK[i], Rect2(24, 68, 308, 56), 17)
		for j in 4:
			Kit.box(card, Rect2(236 + 20*j, 30, 15, 18), Kit.GOLD if j <= i else Kit.EDGE, Color.TRANSPARENT, 2)
	Kit.heading(_canvas, "02    ZUSATZREGELN   /   FREI KOMBINIERBAR", Vector2(76, 316), 850)
	var modules := MODULES.filter(func(entry: Array) -> bool: return not (friends and entry[0] == "solo"))
	var w := (1448.0 - 13.0 * (modules.size() - 1)) / modules.size()
	for i in modules.size():
		var entry: Array = modules[i]
		var card := _card(entry[0], Rect2(74 + i * (w + 13), 359, w, 310), i + 4)
		Kit.Draft.fit(Kit.label(card, "", Rect2(16, 20, w - 100, 25), 13, Kit.GOLD), entry[2], 13)
		Kit.Draft.fit(Kit.label(card, "", Rect2(16, 46, w - 32, 46), 29, Kit.WHITE, Kit.Draft.title), entry[1], 29)
		Kit.body(card, entry[3], Rect2(16, 96, w - 32, 154), 14, Kit.WHITE)
		for j in entry[4].size():
			var icon := load("res://assets/textures/tokens/%s.svg" % entry[4][j]) as Texture2D
			HudSkin.picture(card, icon, Rect2(14 + j * 30, 261, 27, 27)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists("res://assets/textures/challenges/%s.webp" % entry[0]):
			var art := Kit.button(card, "KARTE ANSEHEN", Rect2(w - 138, 256, 126, 38), 12, "flat")
			art.pressed.connect(_show_print.bind("challenges/" + entry[0]))
	Kit.box(_canvas, Rect2(74, 678, 1448, 62), Kit.DEEP, Color.TRANSPARENT, 6)
	Kit.label(_canvas, "SENTINEL", Rect2(90, 693, 118, 34), 21, Kit.GOLD, Kit.Draft.title)
	for i in 4:
		var b := Kit.button(_canvas, "AUS" if i == 0 else SentinelProtocol.NUMBERS[i-1],
			Rect2(210+i*82,688,76,42),18)
		b.name = "Sentinel%d" % i
		b.pressed.connect(func():
			_draft.sentinel = i
			_refresh())
		_hunters.append(b)
	_read = Kit.button(_canvas, "KARTE ANSEHEN", Rect2(548,688,158,42),15)
	_read.pressed.connect(func(): _show_print("sentinels/challenge%d" % _draft.sentinel))
	Kit.body(_canvas, "Ein Jäger reagiert auf jede gespielte Heldenkarte. Erst unter Druck ist er verwundbar. In Days of Future Past spielen die Sentinels nach eigenen Regeln.", Rect2(726,689,780,48),14)
	Kit.box(_canvas, Rect2(74, 748, 1448, 62), Kit.DEEP, Color.TRANSPARENT, 6)
	Kit.label(_canvas, "TAKEOVER", Rect2(90, 763, 118, 34), 21, Kit.GOLD, Kit.Draft.title)
	for i in LIMITS.size():
		var b := Kit.button(_canvas, ["AUS", "9 FELDER", "BRUTAL · 6"][i], Rect2(210+i*109,758,103,42),16)
		b.name = "Takeover%d" % LIMITS[i]
		b.pressed.connect(func():
			_draft.takeover = LIMITS[i]
			_refresh())
		_takeover.append(b)
	_takeover_print = Kit.button(_canvas, "KARTE ANSEHEN", Rect2(548,758,158,42),15)
	_takeover_print.pressed.connect(func():
		_show_print("challenges/brutal_takeover" if int(_draft.takeover) == 6 else "challenges/takeover", true))
	Kit.body(_canvas, "Nach dem Überlauf kommen überzählige Handlanger und Zivilisten auf die Karte. Sobald das letzte Feld belegt ist, verlieren die Helden.", Rect2(726,759,780,48),14)
	Kit.button(_canvas, "ZURÜCK", Rect2(74, 818, 186, 62), 21, "flat").pressed.connect(queue_free)
	Kit.button(_canvas, "ZURÜCKSETZEN", Rect2(276, 818, 220, 62), 20).pressed.connect(func():
		_draft.clear()
		_refresh())
	if friends:
		Kit.button(_canvas, "ÜBERNEHMEN", Rect2(1252, 818, 270, 62), 24, "gold").pressed.connect(_apply.bind(false))
	else:
		Kit.button(_canvas, "ÜBERNEHMEN", Rect2(1016, 818, 220, 62), 21).pressed.connect(_apply.bind(false))
		Kit.button(_canvas, "TEAM WÄHLEN", Rect2(1252, 818, 270, 62), 24, "gold").pressed.connect(_apply.bind(true))
	_refresh()


func _card(key: String, rect: Rect2, i: int) -> Button:
	var b := Kit.button(_canvas, "", rect, 18)
	b.name = key
	b.pressed.connect(_toggle.bind(key))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rim := Kit.box(b, Rect2(Vector2.ZERO, rect.size), Color("#10345688"), Kit.GOLD, 9)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flag := Kit.label(b, "", Rect2(rect.size.x - 85, 16, 75, 30), 20, Kit.GOLD, Kit.Draft.title, true)
	flag.visible = i >= 4
	_items[key] = [rim, flag]
	Kit.appear(b, 0.035 * i)
	return b


func _refresh() -> void:
	var chosen := int(_draft.get("sentinel", 0))
	for i in _hunters.size():
		Kit.Draft.style(_hunters[i],18,"gold" if i == chosen else "flat")
	_read.disabled = chosen == 0
	var limit := int(_draft.get("takeover", 0))
	for i in LIMITS.size():
		Kit.Draft.style(_takeover[i], 16, "gold" if limit == LIMITS[i] else "flat")
	_takeover_print.disabled = limit == 0
	for key in _items:
		var active: bool = key == _draft.get("difficulty", "standard") or _draft.get(key, false)
		_items[key][0].visible = active
		_items[key][1].text = "AKTIV" if active else "AUS"
		_items[key][1].modulate = Color.WHITE if active else Kit.PALE
		_items[key][0].get_parent().modulate = Color.WHITE if active else Color("#c4d2ec")


func _toggle(key: String) -> void:
	if key in Rules.LEVELS:
		_draft.difficulty = key
	else:
		_draft[key] = not _draft.get(key, false)
	_refresh()
	Kit.appear(_items[key][0], 0, 4)


func _apply(play: bool) -> void:
	_accept.call(_draft, play)
	queue_free()


func _show_print(key: String, photo := false) -> void:
	_preview = Kit.button(_canvas, "", Rect2(0, 0, 1600, 900), 18, "flat")
	_preview.pressed.connect(_preview.queue_free)
	var shade := Kit.box(_preview, Rect2(0, 0, 1600, 900), Color("#020b1aef"), Color.TRANSPARENT, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var area := Rect2(300, 46, 1000, 750) if photo else Rect2(512, 46, 576, 752)
	var art := HudSkin.picture(_preview, load("res://assets/textures/" + key + (".jpg" if photo else ".webp")), area)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Kit.appear(art)
	Kit.label(_preview, "ZUM SCHLIESSEN KLICKEN", Rect2(0, 812, 1600, 44), 24, Kit.WHITE, Kit.Draft.title, true)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_preview):
			_preview.queue_free()
		else:
			queue_free()
