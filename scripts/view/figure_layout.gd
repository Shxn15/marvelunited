extends RefCounted
## Shared figure placement geometry; no nodes or game state are mutated here.

static func spacing(count: int) -> float:
	return minf(1.64, 5.85 / count)


static func offset(index: int, count: int) -> Vector3:
	return Vector3((index - (count-1)*0.5)*spacing(count), 0.018, 0.72)


static func scale_for_count(count: int) -> Vector3:
	return Vector3.ONE * (spacing(count) / 1.64)


## Hunters stand behind a second row of heroes. They are always added last.
static func with_hunters(index: int, count: int, hunters: int) -> Dictionary:
	var heroes := count - hunters
	var large := index >= heroes
	var row := hunters if large else heroes
	var j := index - heroes if large else index
	var scale_factor := 1.95 if large else minf(1.0, 3.65 / row)
	var stride := minf(8.95 / row, 1.6 * scale_factor) if large else minf(5.98 / row, 1.68)
	var z := 0.36 if heroes == 0 else -0.66 if large else 1.22
	return {"offset":Vector3((j - (row-1)*0.5)*stride,0.018,z), "scale":scale_factor}
