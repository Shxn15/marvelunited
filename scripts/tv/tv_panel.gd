extends ColorRect
## The window that lets phones in: the code to scan, how it goes, and who is there already.

const Layout := preload("res://scripts/view/selection_layout.gd")
const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Qr := preload("res://scripts/tv/pairing_qr.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const WINDOW := Rect2(236, 148, 1128, 604)
const CODE := Rect2(876, 190, 430, 430)
const STEPS := ["Handy ins selbe WLAN wie dieser PC", "Code mit der Handykamera scannen", "Link antippen, fertig"]

signal closed
signal stopped
## All phones need a new code.
signal renewed
signal network_wanted

var _canvas: Control
var _phones: Phones
var _places: Array[Control] = []
var _go: Button


## `url`: what the code says, "" without a network. `networks`: how many there are to choose from.
func setup(phones: Phones, url: String, networks: int) -> void:
	name = "TvPanel"
	_phones = phones
	color = Color(0.008, 0.026, 0.066, 0.80)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Layout.make_canvas(self)
	LobbyKit.pane(_canvas, WINDOW, LobbyKit.SKY, {"corner": 24.0, "reach": 96.0, "solid": 0.94})
	Kit.lettering(_canvas, "HANDY VERBINDEN", Vector2(288, 186), 58)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(294, 262), Vector2(372, 262), Vector2(369, 268), Vector2(291, 268)])
	bar.color = Kit.GOLD
	_canvas.add_child(bar)
	if url.is_empty():
		Kit.body(_canvas, "Kein Heimnetz gefunden. Verbinde den PC mit deinem WLAN oder Router und öffne den TV-Modus noch einmal.", 520, 22).position = Vector2(292, 296)
	else:
		for i in STEPS.size():
			Kit.lettering(_canvas, str(i + 1), Vector2(292, 292 + i * 50), 34, Kit.GOLD)
			Kit.body(_canvas, STEPS[i], 480, 22).position = Vector2(334, 299 + i * 50)
		_draw_code(url)
	for i in Phones.MOST:
		_places.append(_place(i))
	var off := LobbyKit.key(_canvas, "TV-MODUS AUS", Rect2(288, 676, 178, 46), 18)
	off.name = "Off"
	off.pressed.connect(stopped.emit)
	if not url.is_empty():
		var renew := LobbyKit.key(_canvas, "NEUER CODE", Rect2(480, 676, 158, 46), 18)
		renew.name = "Renew"
		renew.tooltip_text = "Alle Handys müssen den neuen Code scannen"
		renew.pressed.connect(renewed.emit)
		if networks > 1:
			var other := LobbyKit.key(_canvas, "ANDERES NETZ", Rect2(652, 676, 168, 46), 18)
			other.name = "Network"
			other.tooltip_text = "Der PC hängt an mehreren Netzen. Lädt der Link nicht, nimm das nächste."
			other.pressed.connect(network_wanted.emit)
	_go = LobbyKit.key(_canvas, "WEITER", Rect2(1130, 676, 176, 46), 24)
	_go.name = "Go"
	_go.pressed.connect(closed.emit)
	refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func _draw_code(url: String) -> void:
	var plate := Polygon2D.new()
	var outer := CODE.grow(16)
	plate.polygon = GlassKey.outline(outer, 26.0)
	plate.color = Color("#f4fbff")
	_canvas.add_child(plate)
	var code := HudSkin.picture(_canvas, ImageTexture.create_from_image(Qr.render(url)), CODE)
	code.name = "Code"
	code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Kit.lettering(_canvas, url.get_slice("/", 2) + "   ·   NUR IM EIGENEN HEIMNETZ", Vector2(292, 456), 17, Kit.MUTED, 1)


## One of the four places for a phone.
func _place(index: int) -> Control:
	var box := Control.new()
	box.name = "Phone%d" % (index + 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(288 + index * 138, 500)
	box.size = Vector2(128, 142)
	_canvas.add_child(box)
	return box


## Who is there now.
func refresh() -> void:
	var there := 0
	for i in _places.size():
		var box := _places[i]
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
		var phone := _phones.of_number(i + 1)
		var here := phone != null and phone.here()
		there += int(here)
		LobbyKit.pane(box, Rect2(Vector2.ZERO, box.size), LobbyKit.GOLD if here else LobbyKit.DIM, {"corner": 13.0, "reach": 30.0, "solid": 0.92 if here else 0.55})
		var screen := Handset.new(here)
		screen.position = Vector2(64, 48)
		box.add_child(screen)
		LobbyKit.centered(box, "HANDY %d" % (i + 1), 64, 84, 20, Kit.PAPER if here else Kit.MUTED)
		LobbyKit.centered(box, "DABEI" if here else "WEG" if phone != null else "FREI", 64, 108, 16, Kit.GOLD if here else Kit.MUTED, 1)
	for state: String in ["normal", "hover", "pressed"]:
		_go.add_theme_stylebox_override(state, GlassKey.make(Color("#ffe9a8"), Color("#ffc22e")) if there > 0 else GlassKey.make(GlassKey.LINE, GlassKey.FILL))
	for name_of: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_go.add_theme_color_override(name_of, MenuEntry.INK if there > 0 else Kit.SOFT)
	_go.text = "WEITER" if there > 0 else "SCHLIESSEN"
	_go.add_theme_font_size_override("font_size", 24 if there > 0 else 20)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()


## A telephone lying on its side, with a light when somebody holds it.
class Handset extends Control:
	var _on := false

	func _init(on: bool) -> void:
		_on = on
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tint := LobbyKit.GOLD if _on else LobbyKit.DIM
		var body := GlassKey.outline(Rect2(-33, -19, 66, 38), 7.0)
		if _on:
			draw_colored_polygon(body, Color(tint, 0.20))
		draw_polyline(body + PackedVector2Array([body[0]]), tint, 2.4, true)
		draw_line(Vector2(-26, -5), Vector2(-26, 5), tint, 2.4, true)
		if _on:
			draw_polyline(PackedVector2Array([Vector2(-7, 1), Vector2(-1, 7), Vector2(11, -7)]), tint, 3.2, true)
