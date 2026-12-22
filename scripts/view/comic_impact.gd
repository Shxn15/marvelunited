class_name ComicImpact
extends Node2D

static var studio_profile := preload("res://design/studio.tres")
## Short-lived ink and smoke on the table. Project the wave from the X/Z
## plane every frame, so it stays attached while the player turns the camera.

enum Kind { STRIKE, LAND, RIPPLE, BAM, FULL, GLINT }
const INK := Color("#17223a")
const FLASH := Color("#fff9d6")
const BAM_ICON := preload("res://assets/textures/tokens/bam.svg")
const CRISIS := preload("res://assets/textures/tokens/crisis.svg")
var camera: Camera3D
var origin: Vector3
var kind: Kind
var radius: float
var accent: Color
## BAM! burst detail from the villain data (bam.visual): "thugs", "fear" or "crisis".
var bam_visual := ""
var show_damage := false
var damage_text := "−1"
var elapsed := 0.0
var duration := 0.55
## Below 1 for slow motion.
var speed := 1.0
var _birth_frame := Engine.get_process_frames()


static func play(hud: Control, cam: Camera3D, at: Vector3, type: Kind, reach: float, tint: Color, visual := "") -> ComicImpact:
	var fx := ComicImpact.new()
	fx.camera = cam
	fx.origin = at
	fx.kind = type
	fx.radius = reach * studio_profile.effekt_radius
	fx.accent = tint
	fx.bam_visual = visual
	fx.duration = [0.56,0.42,0.25,1.05,0.78,0.5][type] * studio_profile.effekt_dauer
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.add_child(fx)
	hud.move_child(fx,0)
	return fx


func _process(delta: float) -> void:
	# A tween callback may spawn the impact during this very frame. The
	# preceding frame time belongs to the swing, not to the flash.
	if Engine.get_process_frames() != _birth_frame:
		elapsed += delta * speed
	if elapsed >= duration or not is_instance_valid(camera):
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(camera) or camera.is_position_behind(origin):
		return
	var t := clampf(elapsed/duration,0,1)
	var c := camera.unproject_position(origin)
	var r := c.distance_to(camera.unproject_position(origin+camera.global_basis.x*radius))
	var falloff := 1.0 - smoothstep(0.59,1.0,t)
	self_modulate.a = falloff
	if kind == Kind.FULL:
		var pos := c + Vector2(0,-16*t)
		draw_string_outline(TableStyle.display_font,pos-Vector2(50,0),"VOLL",HORIZONTAL_ALIGNMENT_CENTER,100,24,7,INK)
		draw_string(TableStyle.display_font,pos-Vector2(50,0),"VOLL",HORIZONTAL_ALIGNMENT_CENTER,100,24,TableStyle.GOLD)
		return
	if kind == Kind.GLINT:
		_glint(t)
		return
	var reach := 1.0 - pow(1.0-t,4.0)
	var pitch := clampf(absf(camera.global_basis.z.y),0.25,1.0)
	# Two broken pressure fronts, with a much faster, bright leading edge.
	for j in 2:
		var distance := r * (0.15+reach) * (1.0 - j*0.24)
		var width := maxf(1.0,r*(0.1-j*0.04)*(1.0-t))
		draw_set_transform(c,0,Vector2(1,pitch))
		for i in 3:
			var start := TAU*i/3.0 + j*0.75 + t*0.35
			var end := start + 1.94 - t*0.65
			draw_arc(Vector2.ZERO,distance,start,end,20,Color(INK,0.64),width+2.0,true)
			draw_arc(Vector2.ZERO,distance,start,end,20,FLASH if j == 0 else accent,width,true)
	draw_set_transform(Vector2.ZERO)
	if kind == Kind.RIPPLE:
		return
	if t < 0.36:
		_star(c, r*(0.58+reach*0.47)*(1.0-smoothstep(0.13,0.36,t)))
	if kind == Kind.BAM:
		_bam(c,r,t)
		return
	_smoke(t,reach,r)
	_shards(c,r,t,pitch)
	if show_damage:
		var rise := 1.0 - pow(1.0-t,3.0)
		var size := int(clampf(r*0.88,21,62)*(1.0+0.20*sin(PI*smoothstep(0,0.28,t))))
		var at := c + Vector2(-60,r*(0.16-0.60*rise))
		draw_string_outline(TableStyle.display_font,at,damage_text,HORIZONTAL_ALIGNMENT_CENTER,120,size,maxi(6,size/6),INK)
		draw_string(TableStyle.display_font,at,damage_text,HORIZONTAL_ALIGNMENT_CENTER,120,size,FLASH)


## A few small stars around the rim, one after the other.
func _glint(t: float) -> void:
	self_modulate.a = studio_profile.stein_glitzern
	var unit := camera.unproject_position(origin).distance_to(camera.unproject_position(origin+camera.global_basis.x))
	for i in 5:
		var life := clampf((t-i*0.13)/0.48,0,1)
		if life <= 0.0 or life >= 1.0:
			continue
		var angle := 2.4*i+0.9
		var place := origin+Vector3(cos(angle),0.05,sin(angle)*0.66)*radius
		var size := unit*(0.15+0.05*sin(i*2.7))*sin(PI*life)
		var shape := PackedVector2Array()
		for j in 8:
			shape.append(Vector2.RIGHT.rotated(TAU*j/8.0+0.5*life)*size*(1.0 if j%2 == 0 else 0.2))
		draw_set_transform(camera.unproject_position(place))
		draw_circle(Vector2.ZERO,size*0.62,Color(accent,0.34),true,-1,true)
		draw_colored_polygon(shape,FLASH)
	draw_set_transform(Vector2.ZERO)


func _star(c: Vector2, r: float) -> void:
	if r < 2.0:
		return
	var shape := PackedVector2Array()
	for i in 24:
		var size := 0.36 if i%2 else 1.0 if i%4 == 0 else 0.74
		shape.append(c+Vector2.RIGHT.rotated(TAU*i/24.0+0.12)*r*size)
	draw_colored_polygon(shape,FLASH)
	shape.append(shape[0])
	draw_polyline(shape,accent,maxf(1,r*0.09),true)


func _smoke(t: float, reach: float, r: float) -> void:
	# Two ink passes join the scalloped lobes into one ring. Different
	# lift-offs and decay times break it into drifting wisps at the end.
	var centers := PackedVector2Array()
	var sizes := PackedFloat32Array()
	var count := 18 if kind == Kind.STRIKE else 13
	for i in count:
		var angle := TAU*(i+0.24)/count + 0.09*t
		var variation := 0.5+0.5*sin(17.37*i)
		var dir := Vector3(cos(angle),0,sin(angle))
		var drift := (0.10+0.86*reach) * (0.92+variation*0.17)
		var lift := 0.04+(0.10+0.30*variation)*t*t
		var pos := camera.unproject_position(origin+radius*(dir*drift+Vector3.UP*lift))
		var puff := r * (0.17+variation*0.095) * smoothstep(0.0,0.15,t)
		puff *= 1.0-smoothstep(0.32+0.14*variation,0.88+0.12*variation,t)
		if puff < 0.6:
			continue
		centers.append(pos)
		sizes.append(puff)
		centers.append(pos+Vector2(-0.56,-0.36)*puff)
		sizes.append(puff*0.72)
	for i in centers.size():
		draw_circle(centers[i],sizes[i]+clampf(r*0.035,1.2,3.8),INK,true,-1,true)
	for i in centers.size():
		draw_circle(centers[i],sizes[i],Color("#a1bad0"),true,-1,true)
	for i in centers.size():
		var p := centers[i]-Vector2(0.08,0.16)*sizes[i]
		draw_circle(p,sizes[i]*0.83,Color("#edf7ff"),true,-1,true)
		if i%2 == 0:
			draw_arc(p,sizes[i]*0.62,3.5,5.1,10,Color.WHITE,maxf(1.0,sizes[i]*0.22),true)


func _shards(c: Vector2, r: float, t: float, pitch: float) -> void:
	for i in 16:
		var progress := clampf(t*(1.15+0.28*sin(i*7.6)),0,1)
		if r*(1.0-progress) < 3.0:
			continue
		var dir := Vector2.RIGHT.rotated(TAU*i/16.0 + 0.24)
		dir.y *= pitch
		var tip := c + dir * r * (0.33 + (1.0-pow(1.0-progress,3.0))*(1.27+0.32*cos(i*4.3)))
		tip.y -= r * (0.12+0.4*absf(sin(i*3.9))) * sin(PI*progress)
		var tail := tip-dir*r*0.48*(1.0-progress)
		var side := dir.orthogonal()*r*0.08*(1.0-progress)
		var fleck := PackedVector2Array([tip,tail+side,tail-side])
		draw_colored_polygon(fleck,accent if i%3 else FLASH)
		fleck.append(tip)
		draw_polyline(fleck,INK,1.2,true)


func _bam(c: Vector2, r: float, t: float) -> void:
	var size := clampf(r*1.78,94,174)*(smoothstep(0,0.16,t)+0.15*sin(PI*smoothstep(0.07,0.25,t)))
	var at := c - Vector2(0,r*0.74+14*t)
	draw_set_transform(at,-0.095+0.095*t)
	draw_texture_rect(BAM_ICON,Rect2(-size*0.5,-size/3,size,size*2/3),false)
	draw_set_transform(Vector2.ZERO)
	var reveal := smoothstep(0.15,0.36,t)
	if reveal <= 0.0:
		return
	var pos := at + Vector2(0, size*0.42)
	match bam_visual:
		"thugs":
			for i in 3:
				var spread := smoothstep(0.12+i*0.065,0.37+i*0.065,t)
				var side := size*0.28*spread
				var offset := Vector2(i-1,0)*size*spread*0.32
				draw_texture_rect(LocationView.TOKENS[Sym.THUG],Rect2(pos+offset-Vector2.ONE*side/2,Vector2.ONE*side),false)
		"fear":
			var fs := maxi(1,int(25*reveal))
			draw_string_outline(TableStyle.display_font,pos-Vector2(94,0),"FURCHT +2",HORIZONTAL_ALIGNMENT_CENTER,188,fs,7,INK)
			draw_string(TableStyle.display_font,pos-Vector2(94,0),"FURCHT +2",HORIZONTAL_ALIGNMENT_CENTER,188,fs,Color("#ffaf81"))
		"crisis":
			var side := size*0.45*reveal
			draw_texture_rect(CRISIS,Rect2(pos-Vector2.ONE*side/2,Vector2.ONE*side),false)
