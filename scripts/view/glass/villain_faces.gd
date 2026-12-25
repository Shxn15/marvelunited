class_name VillainFaces
extends RefCounted
## Where the face is on the portrait of a villain (data/villain_faces.json: left, right, crown
## and chin as parts of the picture, then see glow()), so that no window cuts off a head.

const DATA := "res://data/villain_faces.json"
## For portraits nobody has measured.
const USUAL := [0.18, 0.86, 0.02, 0.56]
static var _boxes := {}


static func box(id: String) -> Array:
	if _boxes.is_empty():
		_boxes = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _boxes.get(id, USUAL)


## How much of what is red or yellow in the picture may burn when the villain stands in the sky
## (MenuStage): all of it where that is only its eyes, little where it is the whole costume.
static func glow(id: String) -> float:
	var face := box(id)
	return face[4] if face.size() > 4 else 0.35


## The place of the whole picture that puts the face into `room` (its middle, at most that large).
static func place(id: String, texture: Texture2D, middle: Vector2, room: Vector2) -> Rect2:
	var face := box(id)
	var ratio := float(texture.get_height()) / texture.get_width()
	var wide: float = minf(room.y / ((face[3] - face[2]) * ratio), room.x / (face[1] - face[0]))
	var at: Vector2 = middle - Vector2(wide * (face[0] + face[1]), wide * ratio * (face[2] + face[3])) * 0.5
	at.y = minf(0.0, at.y)
	if at.x > 0.0 and at.x < room.x * 0.11:
		at.x = 0.0
	return Rect2(at, Vector2(wide, wide * ratio))
