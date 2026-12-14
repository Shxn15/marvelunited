extends RefCounted
## Pure master-plan geometry and printed placement order. No effects are applied here.

static func wrap_location(index: int, count: int) -> int:
	return posmod(index, count)


static func placements(card: MasterPlanCard, origin: int, count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var offsets := {"left": -1, "center": 0, "right": 1}
	# Left, center, right; thugs before civilians within each location.
	for key in MasterPlanCard.SPAWN_KEYS:
		var tokens: Array = card.spawn.get(key, [])
		var location := wrap_location(origin + int(offsets[key]), count)
		for token in [Sym.THUG, Sym.CIVILIAN]:
			for i in tokens.count(token):
				result.append({"location": location, "token": token, "key": key})
	return result
