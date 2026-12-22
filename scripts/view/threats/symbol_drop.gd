class_name SymbolDrop
extends Node3D
## WIP "Symbole als Spielsteine": a piece on its way to a threat card. It leaves the hero in a
## small arc, hangs above its field for a moment and is slammed down like a stamp. The
## playback moves it (`way` from 0 to 1) and shows the piece on the card when it is there.

static var studio_profile := preload("res://design/studio.tres")
## Above the field, and from here on straight down.
const ABOVE := 0.62
## Farthest start, so that the arc stays small when the hero acts from another location, and
## the start without a hero.
const FAR := 6.5
const ASIDE := 2.4
## Height of the hands of a figure.
const HAND := 1.15

var way := 0.0:
	set(value):
		way = value
		_pose()

var _tile: LocationView
var _field := 0
var _start := Vector3.ZERO
var _piece: MeshInstance3D
var _shade: MeshInstance3D


## `from`: the figure that puts it down; without one it comes from the middle of the table.
static func launch(board: BoardView, tile: LocationView, field: int, from: Puck) -> SymbolDrop:
	var drop := SymbolDrop.new()
	drop._tile = tile
	drop._field = field
	board.add_child(drop)
	var end := tile.piece_at_rest(field).origin
	var side := Vector3(-end.x, 0.0, -end.z).normalized() * ASIDE + Vector3.UP * HAND
	if from != null and from.visible:
		side = from.global_position + Vector3.UP * HAND - end
	drop._start = end + side.limit_length(FAR)
	var symbol := tile.symbol_on(field)
	drop._piece = SymbolShape.piece(symbol, studio_profile.stein_dicke)
	drop.add_child(drop._piece)
	drop._shade = SymbolShape.shadow(drop, symbol, Vector3.ZERO, 0.34, 0.0)
	drop.way = 0.0
	return drop


func _pose() -> void:
	# The card may still move from the piece before this one.
	var end := _tile.piece_at_rest(_field)
	var over := 1.0 - pow(1.0 - minf(1.0, way / ABOVE), 2.0)
	var top := maxf(_start.y, end.origin.y) + studio_profile.stein_bogen
	var fall := maxf(0.0, way - 0.5) * 2.0
	var at := _start.lerp(end.origin, over)
	at.y = lerpf(_start.y, top, sin(PI * minf(way, 0.5))) if way < 0.5 else lerpf(top, end.origin.y, fall * fall * fall)
	# Shows its picture to the player on the way, and lies flat before it hits.
	var lean := deg_to_rad(studio_profile.stein_neigung) * (1.0 - smoothstep(0.5, 0.94, way))
	var turn := deg_to_rad(studio_profile.stein_drehung) * (1.0 - smoothstep(0.0, 0.8, way))
	_piece.global_transform = Transform3D(Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, turn) * end.basis, at)
	_piece.scale = Vector3.ONE * lerpf(0.4, 1.0, smoothstep(0.0, 0.3, way))
	# The shadow on the field gathers below it.
	_shade.global_transform = Transform3D(end.basis, Vector3(at.x, end.origin.y + 0.004, at.z))
	_shade.material_override.set_shader_parameter("strength", 0.62 * way * way)
