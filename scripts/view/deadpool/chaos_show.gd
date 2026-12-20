extends RefCounted
## A short comic insert. All motion is driven by the normal playback clock,
## including its skip and disposal paths. No random calls in the presentation.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const UI := preload("res://scripts/view/match_ui.gd")
const MAGENTA := Color("#eb286f")
const LINES := ["WAR WAS?", "DIE NARBE BEHALTE ICH.", "SCHNITT! NOCH MAL.", "ICH WAR KURZ KAFFEE HOLEN."]


static func play(stage: Node, e: Dictionary) -> void:
	var heal: bool = e.kind == "regenerate"
	var setup: bool = e.kind == "chaos_setup"
	if heal:
		stage.hud.story_bar.show_health(stage.game.villain.max_health)
	if stage.skipping:
		return
	if stage._panel:
		stage._panel.hide()
	var root: Control = stage.hud._root
	var panel := Panel.new()
	panel.name = "ComicInsert"
	UI.panel(panel)
	root.add_child(panel)
	panel.z_index = 16
	panel.size = Vector2(504, 146 if heal else 204)
	var home := Vector2(root.size.x - panel.size.x - 26, 181)
	panel.position = home + Vector2(96, 0)
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	var slash := Ink.new()
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slash.size = panel.size
	panel.add_child(slash)
	var x := 116 if heal else 169
	var image := HudSkin.picture(panel, HudSkin.portrait(stage.game.villain.id) if heal else load(stage.game.db.chaos.back),
		Rect2(15, 11, 89, 120) if heal else Rect2(13, 7, 141, 190))
	image.pivot_offset = image.size / 2
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.rotation = -0.16
	var foil := ShaderMaterial.new()
	foil.shader = preload("res://scripts/view/deadpool/pool_foil.gdshader")
	image.material = foil
	var label := "REGENERATION!" if heal else "CHAOS   /   AUFBAU" if setup else "CHAOS   /   %d SCHRITTE" % e.steps
	Kit.label(panel, label, Rect2(x, 12, 309, 28), 19, Kit.GOLD, HudSkin.italic)
	var title: String = LINES[(int(e.count)-1) % LINES.size()] if heal else "DER PFEIL ZEIGT AUF …" if setup else str(e.title).to_upper()
	Kit.label(panel, title, Rect2(x, 40, 478-x, 35), 26, Kit.WHITE, HudSkin.italic)
	var msg := "Volle Leben. Ihr bekommt noch eine Heldenkarte vor meinem nächsten Zug." if heal else str(e.message)
	UI.paragraph(panel, msg, Vector2(x, 79), 482 - x, 15, Kit.WHITE)
	if not heal:
		var note: String = "HIER LAUERT DEADPOOL" if setup else e.name.to_upper()
		Kit.label(panel, note, Rect2(x, 165, 312, 28), 17, UI.CORAL)
	var fly := panel.create_tween().set_parallel()
	fly.tween_property(panel, "position", home, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fly.tween_property(panel, "modulate:a", 1.0, 0.13)
	fly.tween_property(image, "rotation", -0.052, 0.30)
	if not heal:
		fly.tween_property(image, "scale:x", 0.02, 0.12)
		fly.tween_callback(func(): image.texture = load(e.art)).set_delay(0.12)
		fly.tween_property(image, "scale:x", 1.0, 0.17).set_delay(0.12)
	else:
		image.scale = Vector2.ONE * 1.3
		fly.tween_property(image, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	await stage._play(fly)
	if not stage.skipping:
		image.create_tween().tween_method(func(t: float): foil.set_shader_parameter("phase", t), 0.0, 1.0, 0.47)
	var seconds := 1.0 if heal else 1.35 if setup else clampf(0.65 + msg.length() * 0.017, 1.55, 3.2)
	await stage._pulse(e.location, seconds, Kit.GOLD if heal else MAGENTA)
	var out := panel.create_tween().set_parallel()
	out.tween_property(panel, "position:x", home.x + 42, 0.14)
	out.tween_property(panel, "modulate:a", 0.0, 0.13)
	await stage._play(out)
	panel.hide()
	panel.queue_free()


class Ink extends Control:
	func _draw() -> void:
		var edge := size.y - 6.0
		draw_colored_polygon([Vector2(7, 7), Vector2(156, 7), Vector2(84, edge), Vector2(7, edge)], Color("#a9113e"))
		for i in 12:
			for j in int(edge / 10.0):
				if i*10 + j*4 < 136:
					draw_circle(Vector2(12 + i*10, 10 + j*10), 2.8 - i * 0.14, Color("#660b2e"))
		for i in 4:
			var start := Vector2(size.x - 26 - 11*i, 7)
			draw_line(start, start + Vector2(-14, 21), MAGENTA, 6, true)
