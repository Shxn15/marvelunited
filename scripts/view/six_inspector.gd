extends Panel
## The same 3D print, without the removable cards and figures. A frozen
## viewport redraws only on demand, even if the table camera moves.
const Layout := preload("res://scripts/view/selection_layout.gd")
var stage: SubViewport
const SixDashboard := preload("res://scripts/view/six_dashboard.gd")
var model: SixDashboard
var camera: Camera3D
var caption: Label
var index := -1
var names := []


func build(game: GameController, close: Callable) -> void:
	add_theme_stylebox_override("panel",HudSkin.panel("window_dark"))
	stage = SubViewport.new()
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.size = Vector2i(1980,1500)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	model = SixDashboard.new()
	stage.add_child(model)
	model.build(game,true)
	for m in game.six.members.values():
		names.append(m.name.to_upper())
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -90
	stage.add_child(camera)
	camera.current = true
	var picture := HudSkin.picture(self,stage.get_texture(),Rect2(24,62,832,630))
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	caption = HudSkin.label(self,"",Rect2(30,18,249,36),23,TableStyle.GOLD)
	Layout.make_button(self,"GESAMT",Rect2(283,18,111,36),"ice",16).pressed.connect(focus_sector.bind(-1))
	Layout.make_button(self,"MITTE",Rect2(400,18,96,36),"ice",16).pressed.connect(focus_sector.bind(-2))
	Layout.make_button(self,"‹",Rect2(503,18,60,36),"ice",23).pressed.connect(_cycle.bind(-1))
	Layout.make_button(self,"SCHURKE",Rect2(569,18,110,36),"ice",16).pressed.connect(_cycle.bind(1))
	Layout.make_button(self,"›",Rect2(685,18,60,36),"ice",23).pressed.connect(_cycle.bind(1))
	Layout.make_button(self,"ZURÜCK",Rect2(751,18,104,36),"ruby",16).pressed.connect(close)


func _cycle(delta: int) -> void:
	focus_sector(posmod((index if index >= 0 else (-1 if delta > 0 else 0))+delta,6))


func focus_sector(i: int) -> void:
	index = i
	caption.text = names[i] if i >= 0 else "SONDERREGELN" if i == -2 else "SINISTER SIX"
	model.rotation.y = TAU*i/6.0 if i >= 0 else 0.0
	camera.position = Vector3(0,12,2.52 if i >= 0 else 0.0)
	camera.size = 3.42 if i >= 0 else 2.85 if i == -2 else 7.79
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
