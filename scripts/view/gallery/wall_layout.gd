class_name WallLayout
extends RefCounted
## Where pictures hang on the wall of the gallery (PictureWall), as large as they fit. None hangs behind
## whoever stands in the middle.

## The middle of the wall, in pixels below the middle of the picture, and the room it has.
const LEVEL := -108.0
const HIGH := 552.0
const WIDE := 1566.0
## Free for whoever stands in the middle.
const NICHE := 425.0
## Of a wing on either side: from its edge outside inwards, and how high it may be. Its outer pictures are
## nearer to the eye and seen larger.
const EDGE := 780.0
const WING := 575.0
const TALL := 510.0
## A face is so wide to its height; no picture gets wider than that many pixels.
const FACE := 0.78
const LARGEST := 148.0


## Faces: on a ring around the niche, or if they get larger so, on two wings.
static func faces(count: int, everybody := false) -> Dictionary:
	var ring := _ring(count)
	if everybody:
		return ring
	var wings := _wings(count)
	return ring if ring.wide >= wings.wide - 0.5 else wings


## Rows on both sides of the niche and one above it. The corners above stay free: the way back is there.
static func _ring(count: int) -> Dictionary:
	var best := {"wide": 0.0}
	# With fewer rows the one above would hang behind the head of whoever stands there.
	for rows in range(4, 25):
		for side in range(2, 60):
			var niche := ceili(NICHE * 2.0 * side / (WIDE - NICHE))
			var across := side * 2 + niche
			if (rows - 1) * 2 * side + across - 4 < count:
				continue
			var pitch := Vector2(WIDE / across, HIGH / rows)
			if pitch.aspect() > 1.05:
				continue
			var wide := minf(pitch.x, pitch.y * FACE)
			if wide > best.wide:
				best = {"wide": wide, "rows": rows, "side": side, "across": across, "pitch": pitch}
			break
	var places: Array[Vector2] = []
	for row in best.rows:
		for column: int in best.across:
			if column >= 2 and column < best.across - 2 if row == 0 else column < best.side or column >= best.across - best.side:
				places.append(Vector2((column - (best.across - 1) * 0.5) * best.pitch.x * PictureWall.unit() / PictureWall.ROUND, row_at(row, best.rows, best.pitch.y)))
	# What the last row lacks is missing on both sides next to the niche, not on one side alone.
	var last := places.size() - int(best.side) * 2
	var rest := count - last
	if rest > 0:
		places = places.slice(0, last + ceili(rest / 2.0)) + places.slice(places.size() - rest / 2)
	best.places = places.slice(0, count)
	best.dim = best.pitch - Vector2(8, 8)
	return best


## Columns from the outside inwards; one that is not full hangs next to the middle, halfway up.
static func _wings(count: int) -> Dictionary:
	var half := ceili(count / 2.0)
	var best := {"wide": 0.0}
	for rows in range(1, 9):
		var columns := ceili(half / float(rows))
		var wide := minf(minf(FACE * TALL / rows, WING / columns), LARGEST)
		if wide >= best.wide - 0.01:
			best = {"wide": wide, "rows": rows, "pitch": Vector2(wide, wide / FACE)}
	best.places = _columns(count, best.rows, best.pitch, EDGE - best.pitch.x * 0.5)
	best.dim = best.pitch - Vector2(9, 9)
	return best


static func _columns(count: int, rows: int, pitch: Vector2, outside: float) -> Array[Vector2]:
	var half := ceili(count / 2.0)
	var places: Array[Vector2] = []
	for i in count:
		var right := i >= half
		var own := count - half if right else half
		var j := own - 1 - (i - half) if right else i
		var column := floori(j / float(rows))
		var full := mini(rows, own - column * rows)
		var row := j % rows
		if right:
			row = full - 1 - row
		places.append(Vector2(PictureWall.turn_at(800.0 + (1.0 if right else -1.0) * (outside - column * pitch.x)), row_at(row, full, pitch.y)))
	return places


static func row_at(row: int, rows: int, step: float) -> float:
	return LEVEL + (row - (rows - 1) * 0.5) * step


## Cards of this shape (width to height) on both sides, read across from the left where they fill it.
static func cards(count: int, shape: float) -> Dictionary:
	var half := ceili(count / 2.0)
	var best := {"wide": 0.0}
	for rows in range(1, 5):
		var columns := ceili(half / float(rows))
		var room := minf(WING + 10.0, 585.0) / columns
		var wide := minf((TALL / rows - 9.0) * shape, room - 21.0)
		if wide > best.wide + 0.01:
			best = {"wide": wide, "rows": rows, "columns": columns, "pitch": Vector2(minf(room, wide + 23.0), wide / shape + 17.0)}
	var outside: float = EDGE - best.wide * 0.5
	if count == best.rows * best.columns * 2:
		var places: Array[Vector2] = []
		for i in count:
			var column: int = i % (best.columns * 2)
			var from_side := mini(column, best.columns * 2 - 1 - column)
			var x: float = 800.0 + (-1.0 if column < best.columns else 1.0) * (outside - from_side * best.pitch.x)
			places.append(Vector2(PictureWall.turn_at(x), row_at(floori(i / float(best.columns * 2)), best.rows, best.pitch.y)))
		best.places = places
	else:
		best.places = _columns(count, best.rows, best.pitch, outside)
	best.dim = Vector2(best.wide, best.wide / shape)
	return best


## A wide picture on the left (-1) or right (1) wing: all of it, or with this shape (width to height) as
## large as fits into it.
static func panel(side: float, shape := 0.0, high := 507.0) -> Dictionary:
	var dim := Vector2(PictureWall.width(1016.0, 1588.0), high)
	if shape > 0.0:
		dim = Vector2(minf(dim.x, high * shape), minf(high, dim.x / shape))
	return {"at": Vector2((PictureWall.turn_at(1016.0) + PictureWall.turn_at(1588.0)) * 0.5 * side, LEVEL - 10.0), "dim": dim}


## Some pictures of this shape on the left wing, in one or more rows; `lower`: so far below its middle,
## `foot`: the room for letters below each of them.
static func shelf(count: int, shape: float, high := 507.0, lower := 0.0, foot := 0.0) -> Dictionary:
	var best := {"wide": 0.0}
	for rows in range(1, 5):
		var columns := ceili(count / float(rows))
		var wide := minf(minf((high / rows - 14.0 - foot) * shape, 580.0 / maxi(1, columns) - 14.0), 184.0)
		if wide > best.wide + 0.01:
			best = {"wide": wide, "rows": rows, "columns": columns}
	var pitch := Vector2(best.wide + 14.0, best.wide / shape + 14.0 + foot)
	var places: Array[Vector2] = []
	for i in count:
		var row := floori(i / float(best.columns))
		var own := mini(best.columns, count - row * best.columns)
		var x: float = 298.0 + (i % int(best.columns) - (own - 1) * 0.5) * pitch.x
		places.append(Vector2(PictureWall.turn_at(x), LEVEL - 10.0 + lower + (row - (best.rows - 1) * 0.5) * pitch.y))
	return {"places": places, "dim": Vector2(best.wide, best.wide / shape)}
