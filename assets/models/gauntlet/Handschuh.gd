extends Node3D
## Six detachable crystals, indexed from left to right, then the back of the hand and thumb.
## The exported meshes remain unchanged. The local +Y axis points out of each socket.

signal stone_changed(index: int, installed: bool)

const BODY: PackedScene = preload("Handschuh.glb")
const CRYSTALS = [
 preload("Steine/Gem_Soul.glb"), preload("Steine/Gem_Reality.glb"),
 preload("Steine/Gem_Space.glb"), preload("Steine/Gem_Power.glb"),
 preload("Steine/Gem_Mind.glb"), preload("Steine/Gem_Time.glb")
]
const GLASS = preload("Kristall.gdshader")
const IDS = ["Soul","Reality","Space","Power","Mind","Time"]
const COLORS = ["ff8b13","df0726","0b55d9","961162","ffc32c","02aa73"]
const RADII = [0.012375, 0.0135, 0.014355, 0.014985, 0.02043, 0.0149175]
const HALF_HEIGHTS = [0.01575, 0.017325, 0.01764, 0.018225, 0.024345, 0.01575]

@export_flags("Orange", "Rot", "Blau", "Violett", "Gelb", "Grün") var initial_mask: int = 0
@export_range(0.0, 2.0, 0.01) var duration: float = 0.58
@export var realtime_glass: bool = true

var stones: Array[Node3D] = []
var sockets: Array[Node3D] = []
var _anim: Array[Tween] = []
var _progress: Array[float] = []
var _mask: int = 0

func _ready() -> void:
 var body := BODY.instantiate() as Node3D
 add_child(body)
 for i in IDS.size():
  var seat := body.find_child("Socket_" + IDS[i], true, false) as Node3D
  assert(seat != null, "Missing socket " + IDS[i])
  var stone := CRYSTALS[i].instantiate() as Node3D
  seat.add_child(stone)
  stone.transform = Transform3D.IDENTITY
  stone.visible = false
  if realtime_glass:
   var mesh := stone as MeshInstance3D
   if mesh == null:
    mesh = stone.find_child("Gem_" + IDS[i], true, false) as MeshInstance3D
   if mesh != null:
    var mat := ShaderMaterial.new()
    mat.shader = GLASS
    mat.set_shader_parameter("tint", Color(COLORS[i]))
    mesh.material_override = mat
  sockets.append(seat)
  stones.append(stone)
  _anim.append(null)
  _progress.append(1.0)
 set_mask(initial_mask, false)

func has_stone(index: int) -> bool:
 return index >= 0 and index < 6 and (_mask & (1 << index)) != 0

func get_mask() -> int:
 return _mask

func set_mask(bits: int, animate: bool = true) -> void:
 for i in IDS.size():
  set_stone(i, (bits & (1 << i)) != 0, animate)

func set_stone(index: int, installed: bool, animate: bool = true) -> void:
 if index < 0 or index >= stones.size():
  return
 var changed := has_stone(index) != installed
 if not changed and animate:
  return
 var old := _anim[index]
 if old != null and old.is_valid():
  old.kill()
 var end := 0.0 if installed else 1.0
 if installed:
  _mask |= (1 << index)
 else:
  _mask &= ~(1 << index)
 var dt := duration * absf(end - _progress[index])
 if not animate or dt <= 0.001:
  _finish(index, end)
 else:
  stones[index].visible = true
  _pose(_progress[index], index)
  var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
  _anim[index] = tween
  tween.tween_method(_pose.bind(index), _progress[index], end, dt)
  tween.tween_callback(_finish.bind(index, end))
 if changed:
  stone_changed.emit(index, installed)

func _pose(t: float, index: int) -> void:
 # Lift over the retaining lip, temporarily reducing the crystal to clear its rim.
 _progress[index] = t
 var clearance := smoothstep(0.0, 1.0, t * 5.2) * (1.0 - smoothstep(0.36, 0.83, t))
 var size := (1.0 - 0.39 * clearance) * (1.0 - 0.998 * smoothstep(0.81, 1.0, t))
 var pos := Vector3(0.0, RADII[index] * t * 2.52, -HALF_HEIGHTS[index] * 0.37 * smoothstep(0.0, 1.0, t * 3.0))
 stones[index].transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), pos)

func _finish(index: int, end: float) -> void:
 _progress[index] = end
 _anim[index] = null
 stones[index].visible = end == 0.0
 stones[index].transform = Transform3D.IDENTITY
