class_name UnlockNote
extends Control
## WIP "Zugende als Überraschung": beside a place whose threat has just been beaten a small window
## glides in and tells what the place does at the end of a turn. Nothing waits for it.

static var studio_profile := preload("res://design/studio.tres")
const WIDTH := 330.0
const HEAD := 62.0
const GLIDE := 0.40
## Room below for the hand of the hero.
const HAND := 176.0

var _backing: GlassKit.Backing
var _place := Vector2.ZERO
var _age := 0.0


static func play(root: Control, board: BoardView, loc: LocationState) -> UnlockNote:
	var note := UnlockNote.new()
	root.add_child(note)
	note._fill(loc)
	note._put(root, board, loc.index)
	note._process(0.0)
	return note


func _fill(loc: LocationState) -> void:
	name = "UnlockNote"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 54
	var picture: Texture2D = load(loc.texture) if ResourceLoader.exists(loc.texture) else null
	_backing = GlassKit.Backing.new(Vector4.ZERO, picture, HEAD)
	add_child(_backing)
	GlassKit.shade(GlassKit.lettering(self, loc.name.to_upper(), Vector2(20, 8), 28, GlassKit.PAPER, 0, WIDTH - 90.0))
	GlassKit.strip(self, Rect2(12, 50, WIDTH - 24, 36), GlassKit.FREE)
	HudSkin.picture(self, HudSkin.art("check"), Rect2(20, 57, 21, 21))
	GlassKit.lettering(self, "ZUGENDE FREI", Vector2(50, 53), 23)
	var text := GlassKit.body(self, loc.end_of_turn_text, WIDTH - 38.0, 15)
	text.position = Vector2(20, 98)
	size = Vector2(WIDTH, 98.0 + text.get_content_height() + 30.0)
	_backing.size = size


## To the right of the place, or to the left where the screen ends; above the hand.
func _put(root: Control, board: BoardView, index: int) -> void:
	var middle := board.location_position(index)
	var into := root.get_global_transform_with_canvas().affine_inverse()
	var right := into * board.camera.unproject_position(board.to_global(middle + Vector3(3.2, 0, 0.6)))
	var left := into * board.camera.unproject_position(board.to_global(middle + Vector3(-3.2, 0, 0.6)))
	_place = Vector2(right.x + 10.0, right.y - size.y * 0.5)
	if _place.x + size.x > root.size.x - 12.0:
		_place.x = left.x - size.x - 10.0
	_place.x = clampf(_place.x, 12.0, maxf(12.0, root.size.x - size.x - 12.0))
	_place.y = clampf(_place.y, Hud.TOP_H + 12.0, maxf(Hud.TOP_H + 12.0, root.size.y - HAND - size.y))


func _process(delta: float) -> void:
	_age += delta
	var still: float = studio_profile.hinweis_dauer
	var come := smoothstep(0.0, GLIDE, _age)
	var go := smoothstep(GLIDE + still, GLIDE * 2.0 + still, _age)
	modulate.a = come * (1.0 - go)
	position = _place + Vector2(26.0 * go - 34.0 * (1.0 - come), 0)
	if go >= 1.0:
		queue_free()
