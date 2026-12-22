extends VillainBehaviour
## Juggernaut charges through the ring: his BAM! hits every hero in the locations he
## left, entered or moved through this turn. A K.O. adds a face-down master plan
## instead of the BAM!. Crimson Cosmo Armor brings a cleared Avatar of Cyttorak back.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const AVATAR := "super_tough"

var path: Array = []


func on_villain_turn(g: GameController) -> void:
	path = [g.villain.location]


func on_villain_moved(g: GameController, origin: int, distance: int, direction: int) -> void:
	if path.is_empty():
		path = [origin]
	for step in range(1, distance + 1):
		var index := posmod(origin + step * direction, g.locations.size())
		if index not in path:
			path.append(index)


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.log_msg("  K.O. · kein BAM!, ein Masterplan wird verdeckt angelegt.")
	g.blind_plan()
	return true


func bam_targets(g: GameController) -> Array:
	var targets: Array = []
	for i: int in (path if not path.is_empty() else [g.villain.location]):
		targets.append_array(Rules.present(g, i))
	return targets


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	match key:
		"path":
			var places := path.duplicate() if not path.is_empty() else [g.villain.location]
			for i in places:
				Kit.damage(g, Rules.present(g, i), 1)
		"armor_cw":
			_return_avatar(g, 1)
		"armor_ccw":
			_return_avatar(g, -1)


## Crimson Cosmo Armor: a cleared Avatar of Cyttorak returns at the next location
## without a threat in the given direction.
func _return_avatar(g: GameController, direction: int) -> void:
	var source: LocationState = null
	for loc: LocationState in g.locations:
		if loc.threat != null and not loc.threat.is_active() and loc.threat.passives.has(AVATAR):
			source = loc
			break
	if source == null:
		g.log_msg("  Crimson Cosmo Armor · keine beseitigte Avatar of Cyttorak.")
		return
	var distance := Rules.next_location(g, g.villain.location, func(l: LocationState) -> bool: return not l.has_active_threat(), direction)
	if distance == 0:
		return
	var target: LocationState = g.locations[posmod(g.villain.location + distance * direction, g.locations.size())]
	for data: Dictionary in g.db.villains[g.villain.id].threats:
		if data.id == source.threat.id:
			source.threat = null
			target.threat = ThreatCard.from_dict(data, g.heroes.size())
			break
	g.log_msg("  Crimson Cosmo Armor · %s kehrt in %s zurück." % [target.threat.name, target.name])
	g.cue({"kind":"notice", "title":"Crimson Cosmo Armor", "message":"%s kehrt in %s zurück." % [target.threat.name, target.name]})
