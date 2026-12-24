extends CanvasLayer
## Lives with ReleaseSession so a rematch doesn't need another scan.
const Layout := preload("res://scripts/view/selection_layout.gd")
const Server := preload("res://scripts/tv/local_server.gd")
const Qr := preload("res://scripts/tv/pairing_qr.gd")
const View := preload("res://scripts/tv/controller_view.gd")
var server := Server.new()
var view := View.new()
var _overlay: Control
var _addresses := []
var _index := 0


func _ready() -> void:
	layer = 100
	server.paired.connect(_close)
	server.paired.connect(_take_over)
	set_process(false)
	set_process_input(false)


func _process(_delta: float) -> void:
	view.check_dialog()
	server.poll(view.revision)


func _exit_tree() -> void:
	server.stop()


func show_panel() -> void:
	if is_instance_valid(_overlay):
		return
	_addresses = Server.interfaces()
	_index = maxi(0, _addresses.find(server.last_address()))
	if not server.listener.is_listening():
		_start()
	else:
		_draw_panel()


func _start() -> void:
	server.stop()
	view.remote = false
	view.invalidate()
	if not _addresses.is_empty():
		server.open(_addresses[_index], view.body, view.choose, view.media.serve)
	set_process(server.listener.is_listening())
	_draw_panel()


## Only this locks out the phone paired so far; a new code alone does not.
func _renew() -> void:
	server.forget()
	_start()


func _next_address() -> void:
	_index = (_index + 1) % _addresses.size()
	_start()


func _draw_panel() -> void:
	_close()
	set_process_input(true)
	_overlay = ColorRect.new()
	_overlay.color = Color("#030924df")
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var canvas := Layout.make_canvas(_overlay)
	var panel := Panel.new()
	panel.theme = TableStyle.theme()
	panel.add_theme_stylebox_override("panel", HudSkin.panel("window_dark"))
	Layout.place(canvas, panel, Rect2(255,154,1090,592))
	var online := server.listener.is_listening()
	var paired := online and server.ticket.is_empty()
	HudSkin.mark(panel, Vector2(70,79), TableStyle.GOLD)
	HudSkin.label(panel, "TV-MODUS   /   SINGLEPLAYER", Rect2(103,60,428,45), 25, TableStyle.GOLD)
	var title := "HANDY VERBUNDEN" if paired else "HANDY KOPPELN"
	HudSkin.label(panel, title, Rect2(65,111,480,83), 52, HudSkin.PAPER, HudSkin.italic)
	var lines := ["PC und Handy im selben WLAN verbinden.", "QR-Code mit der Handykamera scannen.", "Link öffnen und dein Team wählen."]
	if not online:
		lines = ["Kein lokales Netz verfügbar.", "Verbinde den PC mit deinem Heimnetz.", "Öffne den TV-Modus erneut."]
	elif paired:
		lines = ["Das Handy steuert die laufende Sitzung.", "Beim Neuverbinden wird der bisherige", "Zugriff beendet und ein neuer Code erzeugt."]
	elif server.knows_phone():
		lines[2] = "Oder das Symbol am Handy öffnen."
	for i in lines.size():
		HudSkin.label(panel, str(lines[i]), Rect2(70,208+i*47,470,44), 27, TableStyle.PAPER, TableStyle.body_font)
	if online:
		HudSkin.label(panel, "Lokales Netz   ·   " + server.authority, Rect2(70,370,472,44), 22, TableStyle.MUTED)
		HudSkin.label(panel, "Nur in einem vertrauten Netzwerk verwenden.", Rect2(70,411,474,39), 19, TableStyle.MUTED)
	if paired or not online:
		Layout.place(panel, preload("res://scripts/view/brand.gd").new(), Rect2(605,123,378,258))
		if paired:
			Layout.make_button(panel, "NEU KOPPELN", Rect2(633,426,326,71), "ruby", 24).pressed.connect(_renew)
	else:
		var code := HudSkin.picture(panel, ImageTexture.create_from_image(Qr.render(server.url())), Rect2(590,66,410,410))
		code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _addresses.size() > 1:
			Layout.make_button(panel, "NETZWERK WECHSELN", Rect2(628,484,334,57), "ice", 20).pressed.connect(_next_address)
		else:
			HudSkin.label(panel, "WARTET AUF HANDY …", Rect2(590,485,410,46), 23, TableStyle.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var close := Layout.make_button(panel, "TV-MODUS AUS" if online else "ZURÜCK", Rect2(65,478,222,64), "ice", 20)
	close.pressed.connect(stop)
	if paired:
		Layout.make_button(panel, "WEITER", Rect2(302,478,201,64), "ruby", 23).pressed.connect(_close)
	close.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if server.ticket.is_empty():
			_close()
		else:
			stop()


func _take_over() -> void:
	view.remote = true


func stop() -> void:
	server.stop()
	view.remote = false
	set_process(false)
	view.invalidate()
	_close()


func _close() -> void:
	set_process_input(false)
	if is_instance_valid(_overlay):
		_overlay.hide()
		_overlay.queue_free()
		_overlay = null
