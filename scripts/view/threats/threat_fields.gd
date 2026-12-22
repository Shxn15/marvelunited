class_name ThreatFields
extends RefCounted
## Where the symbols are printed on a threat card, and how the pieces lie on them. The
## places of every scan are measured (data/threat_fields.json, thousandths of the card);
## a card that is not listed gets the usual row for its number of symbols.

const DATA := "res://data/threat_fields.json"
const ART := "res://assets/textures/"
## The usual row: middle of the card, distance of the fields, and how wide the row can be.
const ROW := Vector2(0.4915, 0.793)
const STEP := 0.324
const WIDTH := 0.642
## Fields closer together than this overlap, like the four on some cards.
const OVERLAP := 1.2

static var _measured := {}


## Middle of every field, in table units from the middle of the card.
static func places(card: ThreatCard) -> PackedVector2Array:
	if _measured.is_empty():
		_measured = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var count := card.fields().size()
	var listed: Array = _measured.get(card.art.trim_prefix(ART), [])
	var result := PackedVector2Array()
	for i in count:
		var at := ROW + Vector2((i - (count - 1) * 0.5) * minf(STEP, WIDTH / maxf(count - 1, 1)), 0.0)
		if listed.size() >= count:
			at = Vector2(listed[i][0], listed[i][1]) * 0.001
		result.append((at - Vector2.ONE * 0.5) * LocationView.THREAT_SIZE)
	return result


## Distance to the field on the left when both overlap, otherwise 0.
static func overlap(at: PackedVector2Array, field: int) -> float:
	var step := at[field].x - at[field - 1].x if field > 0 else 0.0
	return step if step < OVERLAP else 0.0


## How the piece on `field` lies on the card: flat, or on top of the neighbours that were
## there before it. `order` are the covered fields as they were filled.
static func lie(at: PackedVector2Array, field: int, order: Array[int], thickness: float) -> Transform3D:
	var before := order.slice(0, maxi(0, order.find(field)))
	var step := maxf(overlap(at, field), overlap(at, field + 1) if field + 1 < at.size() else 0.0)
	var left := field - 1 in before and overlap(at, field) > 0.0
	var right := field + 1 in before and overlap(at, field + 1) > 0.0
	var lean := 0.0
	var lift := 0.0
	if left and right:
		lift = thickness
	elif left or right:
		# One end stands on the neighbour, the other one on the card.
		lean = atan(thickness / step) * (-1.0 if left else 1.0)
		lift = thickness / step * 0.7
	return Transform3D(Basis(Vector3.BACK, lean), Vector3(at[field].x, lift, at[field].y))
