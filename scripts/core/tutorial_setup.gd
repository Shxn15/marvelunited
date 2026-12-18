extends RefCounted
## Prepares the scenario of the interactive tutorial (data/tutorial.json): Ultron,
## two core heroes, the six core locations in fixed slots and a fixed seed. The
## match runs as a training match without the training room; the coach
## (scripts/view/tutorial/tutorial_coach.gd) stages each step.

const PATH := "res://data/tutorial.json"


static func data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}


## Writes the tutorial into db.scenario and returns the hero ids to start with.
static func prepare(db: ContentDB) -> Array:
	var d := data()
	db.scenario.villain = str(d.get("villain", "ultron"))
	db.scenario["training"] = true
	db.scenario["tutorial"] = true
	db.scenario["solo"] = false
	db.scenario["challenges"] = {}
	db.scenario["training_locations"] = d.get("locations", []).duplicate()
	db.scenario["location_pool"] = d.get("locations", []).duplicate()
	db.scenario["tutorial_seed"] = int(d.get("seed", 0))
	return d.get("heroes", []).duplicate()
