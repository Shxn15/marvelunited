extends Control
## Paired gauges use different shapes as well as color. No input capture.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const ALLOY := preload("res://assets/gui/horsemen/alloy.webp")
const EMBLEM := preload("res://assets/gui/horsemen/sigil.svg")
const CYAN := Color("#79f6fc")
const ROSE := Color("#ff8592")
var caption: Label
var goal: Label
var symbol: TextureRect
var old_state := ""
var icons: Array = []
var stage := -1
var tracks := [-1, -1]
var outcomes := []
var pulse := 0.0:
	set(value):
		pulse = value
		queue_redraw()
var tween: Tween


func _ready() -> void:
	name = "HorsemenTracker"
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_left = -356
	offset_right = -20
	offset_top = 103
	offset_bottom = 211
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol = HudSkin.picture(self,EMBLEM,Rect2(10,11,45,45))
	symbol.pivot_offset = symbol.size * 0.5
	caption = Kit.label(self,"",Rect2(64,7,259,28),20,Kit.WHITE,HudSkin.italic)
	goal = Kit.label(self,"",Rect2(64,33,265,24),14,Kit.PALE,HudSkin.count_font)


func refresh(g: GameController) -> void:
	if g.prelude:
		stage = g.prelude.current
		outcomes.clear()
		for r: Dictionary in g.prelude.stages:
			outcomes.append(-1 if r.id in g.prelude.succeeded else 1 if r.id in g.prelude.defeated else 0)
		caption.text = "%02d / 04   %s" % [stage+1,g.villain.name.to_upper()]
		goal.text = "%s   ·   %d Pläne übrig" % [g.prelude.hud_counter(g),g.villain.deck.size()]
	else:
		tracks = [g.riders.survival,g.villain.plot_value]
		caption.text = "ÜBERLEBEN  %d   /   %d" % tracks
		goal.text = "2 Missionen zum Freischalten" if g.missions_completed == 0 else "Noch 1 Mission zum Freischalten" if g.missions_completed == 1 else "Noch %d bis zur Führung" % maxi(0, tracks[1]-tracks[0]+1)
	var state := str([caption.text,goal.text,outcomes])
	if state == old_state:
		return
	old_state = state
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_property(self,"pulse",0.0,0.50).from(1.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(symbol,"scale",Vector2.ONE,0.4).from(Vector2.ONE*1.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(3,5,333,104),Color("#020a15b8"))
	draw_texture_rect_region(ALLOY,Rect2(0,0,334,104),Rect2(0,20,768,240))
	draw_rect(Rect2(0,0,334,104),Color("#04122e9a"))
	draw_rect(Rect2(0,0,334,104),Color(CYAN,0.45+pulse*0.4),false,1.7)
	draw_line(Vector2(19,1),Vector2(102,1),CYAN,3)
	if stage >= 0:
		for i in 4:
			var x := 12.0 + i * 78
			var color := Kit.GOLD if i == stage else Kit.PALE
			if outcomes[i] != 0:
				color = CYAN if outcomes[i] > 0 else ROSE
			var button := Rect2(x,65,75,27)
			draw_rect(button,Color(color,0.15 if i != stage else 0.34))
			draw_string(HudSkin.count_font,Vector2(x,84),["FAMINE","WAR","PESTILENCE","DEATH"][i],HORIZONTAL_ALIGNMENT_CENTER,75,13,color)
			draw_line(Vector2(x,94),Vector2(x+75,94),color,3 if i == stage else 1)
	else:
		for row in 2:
			var color := CYAN if row == 0 else ROSE
			var y := 69.0+row*21
			draw_string(HudSkin.count_font,Vector2(12,y+4),"ÜBERLEBEN" if row == 0 else "APOKALYPSE",HORIZONTAL_ALIGNMENT_LEFT,88,12,color)
			for i in 16:
				var x := 105.0 + i*13.9
				var tint := color if i < tracks[row] else Color("#38526d")
				if row == 0:
					draw_circle(Vector2(x+5,y),5,tint)
				else:
					draw_rect(Rect2(x,y-5,10,10),tint)
