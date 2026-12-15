class_name MissionEffects
extends Node2D
## BoardPlayback drives the 3D motion and the ink with the same clock.
## Reproject the card edge and the ribbon every frame, even during a camera pan.

const GREEN := Color("#29ff80")
const MINT := Color("#dcffdb")
const SKY := Color("#34e5ff")
const GOLD := Color("#ffda52")
const INK := Color("#10223d")
const TRACE_END := 0.51
const LIFT_START := 0.72
const GONE := 1.16
const LAND := 0.66
var camera: Camera3D
var time := 0.0
var card: Node3D
var flyer: MeshInstance3D
var destination: MeshInstance3D
var _home: Transform3D
var _rim := PackedVector3Array()
var _length := 0.0
var _from: Vector3
var _to: Vector3
var _bend: Vector3
var _target_size := 0.0


static func attach(hud: Control, cam: Camera3D) -> MissionEffects:
	var fx := MissionEffects.new()
	fx.camera = cam
	hud.add_child(fx)
	hud.move_child(fx,0)
	return fx


func complete(mission: Node3D, size: Vector3 = MissionDashboard.CARD_SIZE) -> Tween:
	card = mission
	_home = card.transform
	var corners := BoardMesh.plate_border(size,MissionDashboard.CARD_CUT)
	# Cut the closed path at the middle of the padlock. Measure actual edge
	# lengths so the spark crosses a chamfer just as fast as a long side.
	_rim.append((corners[0]+corners[1])*0.5)
	for i in corners.size():
		_rim.append(corners[(i+1)%corners.size()])
	_rim.append(_rim[0])
	for i in range(1,_rim.size()):
		_length += _rim[i-1].distance_to(_rim[i])
	var tween := create_tween()
	tween.tween_method(_finish_frame,0.0,1.34,1.34)
	return tween


func _finish_frame(seconds: float) -> void:
	time = seconds
	var lift := smoothstep(LIFT_START,1.00,time)
	var leave := smoothstep(0.91,GONE,time)
	# Hold the entire card flat through the green flash, then peel it up,
	# turn and gather it above the revealed ERFÜLLT stamp.
	card.transform = _home
	card.position += Vector3(0.13*sin(PI*lift),0.90*lift+0.69*leave,-0.57*lift)
	card.rotation.x += 0.33*lift
	card.rotation.y -= 0.14*lift+0.30*leave
	card.scale *= (1.0+0.065*sin(PI*lift))*(1.0-0.98*leave)
	if time >= GONE:
		card.hide()
		card.transform = _home
	queue_redraw()


func rescue(marker: MeshInstance3D, slot: MeshInstance3D) -> Tween:
	flyer = marker
	destination = slot
	_from = flyer.global_position
	if slot:
		_to = slot.global_position + Vector3.UP*0.045
		_target_size = slot.mesh.size.x / LocationView.TOKEN_SIDE
		_bend = Vector3.UP.cross(_to-_from).normalized()*0.72
	var tween := create_tween()
	var duration := 0.86 if slot else 0.68
	tween.tween_method(_rescue_frame,0.0,duration,duration)
	return tween


func _path(seconds: float) -> Vector3:
	var lift := 1.0-pow(1.0-clampf(seconds/0.18,0,1),3.0)
	var up := _from + Vector3.UP*(0.78*lift)
	if not destination:
		return up + Vector3.UP*(1.38*smoothstep(0.16,0.56,seconds))
	var t := smoothstep(0.16,LAND,seconds)
	return up.lerp(_to,t) + (_bend+Vector3.UP*2.35)*sin(PI*t)


func _rescue_frame(seconds: float) -> void:
	time = seconds
	var pop := smoothstep(0.0,0.15,time)
	var travel := smoothstep(0.16,LAND,time) if destination else smoothstep(0.26,0.52,time)
	var size := lerpf(1.0+0.38*pop,_target_size,travel)
	flyer.global_position = _path(time)
	flyer.scale = Vector3.ONE*maxf(0.01,size)
	flyer.rotation.y = -0.15*pop*(1.0-travel)+0.44*sin(PI*travel)
	flyer.rotation.x = 0.38*pop*(1.0-travel)
	if travel >= 1.0:
		flyer.hide()
		if destination:
			destination.material_override.albedo_color = Color.WHITE
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(camera):
		return
	if card:
		if card.get_parent().is_visible_in_tree() and not camera.is_position_behind(card.global_position):
			_draw_completion()
	elif flyer and not camera.is_position_behind(_from):
		_draw_rescue()


func _spark(p: Vector2, radius: float, color: Color) -> void:
	if radius < 0.95:
		return
	var star := PackedVector2Array()
	for i in 8:
		var ray := Vector2.RIGHT.rotated(PI*i/4.0)
		star.append(p + ray*Vector2(0.8,1.15)*radius*(1.0 if i%2 == 0 else 0.26))
	draw_colored_polygon(star,color)
	draw_circle(p,radius*0.23,Color.WHITE,true,-1,true)


func _glints(center: Vector2, r: float, phase: float, tint: Color) -> void:
	if phase <= 0.0 or phase >= 1.0:
		return
	for i in 9:
		var t := clampf(phase*1.28-i%3*0.14,0,1)
		var ray := Vector2.RIGHT.rotated(TAU*i/9.0+0.33)
		var p := center + ray*r*(0.39+0.81*t)*(1.0+0.11*cos(5.3*i))
		p.y -= r*0.36*t*t
		_spark(p,(0.09+0.065*(i%2))*r*sin(PI*t),tint if i%3 else GOLD)


func _draw_completion() -> void:
	var center := camera.unproject_position(card.get_parent().to_global(_home.origin))
	var r := center.distance_to(camera.unproject_position(card.get_parent().to_global(_home.origin)+camera.global_basis.x*1.65))
	var line := clampf(r*0.055,1.8,6.0)
	if time < GONE-0.025:
		var trace := clampf((time-0.045)/(TRACE_END-0.045),0,1)
		var flash := smoothstep(TRACE_END,0.60,time)*(1.0-smoothstep(0.67,0.91,time))
		var fade := 1.0-smoothstep(1.00,GONE,time)
		var loop := PackedVector2Array()
		for p in _rim:
			loop.append(camera.unproject_position(card.to_global(p)))
		if flash > 0.0:
			# The top edge includes a collinear start point. Use only the
			# eight true corners when filling the entire printed surface.
			draw_colored_polygon(loop.slice(1,9),Color(GREEN.lerp(MINT,flash*0.26),0.74*flash))
		var visible_rim := _trace(loop,trace)
		if visible_rim.size() >= 2:
			for thickness in [7.0,4.0,2.2]:
				draw_polyline(visible_rim,Color(GREEN,0.72*fade/thickness),line*thickness,true)
			draw_polyline(visible_rim,Color(GREEN,fade),line*1.35,true)
			draw_polyline(visible_rim,Color(MINT,fade),line*0.56,true)
			_spark(visible_rim[-1],line*(3.25+flash)*(1.0-smoothstep(0.60,0.78,time)),MINT)
	_glints(center,r*1.08,(time-TRACE_END)/0.67,MINT)
	var exit_center := camera.unproject_position(card.get_parent().to_global(_home.origin+Vector3(0,1.59,-0.57)))
	_spark(exit_center,r*0.33*sin(PI*smoothstep(1.05,1.34,time)),MINT)


func _trace(loop: PackedVector2Array, progress: float) -> PackedVector2Array:
	var remaining := progress*_length
	var result := PackedVector2Array([loop[0]])
	for i in range(1,_rim.size()):
		var length := _rim[i-1].distance_to(_rim[i])
		if remaining < length:
			if remaining > 0.001:
				result.append(loop[i-1].lerp(loop[i],remaining/length))
			break
		result.append(loop[i])
		remaining -= length
	return result


func _draw_rescue() -> void:
	var c := camera.unproject_position(_from)
	var r := clampf(c.distance_to(camera.unproject_position(_from+camera.global_basis.x)),21,128)
	var phase := clampf(time/0.64,0,1)
	_ring(c,r,phase)
	_glints(c,r*1.10,phase,SKY)
	if destination:
		_ribbon(r)
		if time > LAND-0.04:
			var end := camera.unproject_position(_to)
			var arrival := (time-LAND+0.04)/0.24
			_ring(end,r*0.72,arrival)
			_glints(end,r*0.89,arrival,MINT)
	var size := r*0.49*(smoothstep(0,0.12,time)+0.17*sin(PI*smoothstep(0.06,0.21,time)))
	size *= 1.0-smoothstep(0.38,0.62,time)
	if size > 1.0:
		_heart(c+Vector2(0.46,-0.55-phase*1.08)*r,size)


func _ring(c: Vector2, r: float, phase: float) -> void:
	var width := r*0.12*(1.0-phase)
	if width < 0.55:
		return
	var pitch := clampf(absf(camera.global_basis.z.y),0.35,1.0)
	draw_set_transform(c,0,Vector2(1,pitch))
	var radius := r*(0.40+0.65*(1.0-pow(1.0-phase,3)))
	draw_arc(Vector2.ZERO,radius,0,TAU,48,Color(SKY,0.3),width*3.1,true)
	draw_arc(Vector2.ZERO,radius,0,TAU,48,SKY,width,true)
	draw_arc(Vector2.ZERO,radius,0,TAU,48,Color.WHITE,width*0.40,true)
	draw_set_transform(Vector2.ZERO)


func _ribbon(r: float) -> void:
	# Sample the very same world-space arc as the marker. Taper the tail
	# and leave a small gap at the nose so the civilian stays legible.
	var a := maxf(0.16,time-0.21)
	var b := minf(LAND,time-0.012)
	if b-a < 0.015 or a >= LAND:
		return
	var near := camera.unproject_position(flyer.global_position)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 19:
		var t := i/18.0
		var point := camera.unproject_position(_path(lerpf(a,b,t)))
		if point.distance_to(near) < r*0.38 or (not points.is_empty() and points[-1].distance_to(point)<0.4):
			continue
		points.append(point)
		colors.append(Color(SKY,t*t))
		if i%4 == 2:
			_spark(point+Vector2(0,cos(i)*r*0.20),r*0.11*t,GOLD)
	if points.size() > 1:
		draw_polyline_colors(points,colors,r*0.20,true)
		for i in colors.size():
			colors[i] = Color(Color.WHITE,colors[i].a)
		draw_polyline_colors(points,colors,r*0.075,true)


func _heart(c: Vector2, size: float) -> void:
	var shape := PackedVector2Array()
	for i in 32:
		var a := TAU*i/32.0
		var x := 16.0*pow(absf(sin(a)),3.0)*signf(sin(a))
		var y := 13.0*cos(a)-5.0*cos(2*a)-2.0*cos(3*a)-cos(4*a)
		shape.append(c+Vector2(x,-y)*size/16.0)
	draw_colored_polygon(shape,Color("#ff5072"))
	shape.append(shape[0])
	draw_polyline(shape,INK,maxf(1.3,size*0.16),true)
	draw_arc(c+Vector2(-0.49,-0.19)*size,size*0.32,3.55,4.75,10,Color.WHITE,maxf(1,size*0.14),true)
