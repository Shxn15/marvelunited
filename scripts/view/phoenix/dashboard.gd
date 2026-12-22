extends MissionDashboard
## Phoenix Five: the narrow villain dashboard lies directly on the base. In the campaign
## the dashboards of the villains defeated before lie underneath, so that only their
## BAM! strips show below the current one, the latest first.

const WIDTH := 7.46
## Bottom edge of the lowest strip: where every dashboard ends, above the rewards.
const BOTTOM := 0.17
## Height of the printed BAM! strip as a part of the dashboard, and the layer offset.
const STRIP := 50.0 / 301.0
const LAYER := 0.02
const BASE := Vector2(8.64, 6.04)


func _build_villain(game: GameController) -> Vector3:
	var rules := game.villain.behaviour as PhoenixVillain
	var art: Texture2D = load(game.villain.dashboard)
	var depth := WIDTH * art.get_height() / art.get_width()
	var older := rules.defeated.size()
	var top := BOTTOM - older * depth * STRIP - depth
	_build_base(maxf(top + 0.34, -BASE.y * 0.5))
	BoardMesh.contact(self, Vector2(WIDTH, BOTTOM - top), Vector3(0.03,-0.055,(top + BOTTOM) * 0.5 + 0.05), 0.07, 0.16, 0.8)
	for i in older:
		var data: Dictionary = game.db.villains[rules.defeated[i]]
		_lay(load(data.dashboard), depth, BOTTOM - i * depth * STRIP, i)
	insert = _lay(art, depth, BOTTOM - older * depth * STRIP, older)
	return Vector3(-3.21, 0.07 + older * LAYER, top + depth * 0.655)


func _lay(art: Texture2D, depth: float, bottom: float, layer: int) -> MeshInstance3D:
	return BoardMesh.plate(self, Vector3(WIDTH,0.08,depth), Vector3(0,-0.01 + layer * LAYER,bottom - depth * 0.5),
		0.07, Color.WHITE, art)


## The part of the base from `top` down; the dashboard covers the cut edge.
func _build_base(top: float) -> void:
	var depth := BASE.y * 0.5 - top
	var middle := top + depth * 0.5
	BoardMesh.contact(self, Vector2(BASE.x, depth + 0.16), Vector3(0,-0.245,middle + 0.12), 0.65,0.32,0.9)
	BoardMesh.shade(self, Vector2(BASE.x, depth), Vector2(0, middle))
	var frame := BoardMesh.plate(self, Vector3(BASE.x,0.14,depth), Vector3(0,-0.13,middle), 0.50, Color.WHITE,
		preload("res://assets/textures/dashboard/frame.svg"), Rect2(0, 1.0 - depth / BASE.y, 1, depth / BASE.y))
	frame.get_surface_override_material(0).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
