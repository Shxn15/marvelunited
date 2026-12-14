extends RefCounted
## Shared figure placement geometry; no nodes or game state are mutated here.

static func spacing(count: int) -> float:
	return minf(1.64, 5.85 / count)


static func offset(index: int, count: int) -> Vector3:
	return Vector3((index - (count-1)*0.5)*spacing(count), 0.018, 0.72)


static func scale_for_count(count: int) -> Vector3:
	return Vector3.ONE * (spacing(count) / 1.64)
