extends RefCounted
## Use the same skip and pause controls as printed master plans.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const ALLOY := preload("res://assets/gui/horsemen/alloy.webp")
const EMBLEM := preload("res://assets/gui/horsemen/sigil.svg")


static func play(stage: Node, e: Dictionary) -> void:
	if stage.skipping:
		return
	if e.kind == "rider_move":
		var figure: Puck = stage.board.rider_pucks[e.id]
		var path := stage.create_tween()
		for n in e.steps:
			var dest: Vector3 = stage.board.location_position((e.from+n+1)%stage.game.locations.size()) + Vector3(0,0.02,0.72)
			var origin: Vector3 = stage.board.location_position((e.from+n)%stage.game.locations.size()) + Vector3(0,0.02,0.72)
			path.tween_property(figure,"position",(origin+dest)*0.5+Vector3.UP*0.94,0.088).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			path.tween_property(figure,"position",dest,0.105).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if e.steps:
			await stage._play(path)
		else:
			path.kill()
		stage.board._place_pucks(true)
		return
	var root: Control = stage.hud._root
	var panel := Kit.box(root,Rect2(0,0,466,158),Kit.DEEP,Kit.GOLD,8)
	panel.z_index = 18
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := HudSkin.picture(panel,ALLOY,Rect2(5,5,456,148))
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.clip_contents = true
	var icon := HudSkin.picture(panel,EMBLEM,Rect2(330,17,121,121))
	icon.modulate.a = 0.30
	var photo := HudSkin.picture(panel,load(e.art),Rect2(12,9,99,140))
	photo.pivot_offset = photo.size*0.5
	Kit.label(panel,"REITER   %02d / 04" % (e.stage+1),Rect2(126,13,310,28),16,Kit.GOLD)
	Kit.label(panel,e.title.to_upper(),Rect2(124,39,328,60),37,Kit.WHITE,HudSkin.italic)
	Kit.body(panel,e.message,Rect2(127,101,315,48),16,Kit.WHITE)
	var end := Vector2((root.size.x-panel.size.x)*0.5,124)
	var motion := stage.create_tween()
	motion.tween_property(panel,"position",end,0.28).from(end-Vector2(70,0)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(panel,"modulate:a",1.0,0.18).from(0.0)
	motion.parallel().tween_property(photo,"scale",Vector2.ONE,0.36).from(Vector2(0.1,1.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_interval(0.88)
	motion.tween_property(panel,"modulate:a",0.0,0.22)
	await stage._play(motion)
	panel.queue_free()


static func hit(stage: Node, e: Dictionary) -> void:
	if stage.skipping and not e.get("along", false):
		return
	var pawn: Puck = stage.board.rider_pucks[e.id]
	var angle := pawn.rotation.z
	pawn.visible = true
	pawn.get_node("RiderLife").text = str(e.health)
	stage._note(e,"landed")
	var t := stage.create_tween()
	t.tween_property(pawn,"rotation:z",angle+0.21,0.085)
	t.tween_property(pawn,"rotation:z",angle,0.21).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if e.cleared:
		t.tween_property(pawn,"scale",Vector3.ONE*0.025,0.18)
	await stage._play(t, e)
	pawn.rotation.z = angle
	pawn.visible = not e.cleared
	stage._note(e,"gone")
