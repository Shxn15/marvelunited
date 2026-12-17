extends RefCounted
## Pure UI summaries of the printed deck. Temporary effects and earned tokens
## are not printed symbols. The presentation grades never affect game rules.

const SYMBOLS := [Sym.ATTACK, Sym.MOVE, Sym.HEROIC, Sym.WILD]
const COLORS := [Color("#ff5659"), Color("#95e451"), Color("#ffd856"), Color("#a68aff")]
const ROLES := ["KÄMPFER", "SCOUT", "RETTER", "TAKTIKER", "ALLROUNDER"]
const HINTS := [
	"Viele Angriffe helfen dir, Handlanger und Schergen schnell zu besiegen.",
	"Mit vielen Bewegungen erreichst du schnell Orte, an denen Hilfe nötig ist.",
	"Mit Heldentaten rettest du Zivilisten und beseitigst Bedrohungen.",
	"Joker lassen dir die Wahl zwischen Angriff, Bewegung und Heldentat.",
	"Dein Deck ist vielseitig. Passe deine Aktionen an die Lage auf dem Brett an."
]
# Lower bounds of C, B, A and S for each symbol type.
const BANDS := [[4, 5, 7, 9], [4, 5, 7, 9], [3, 4, 6, 7], [2, 4, 5, 6]]
const GRADES := ["D", "C", "B", "A", "S"]

var hero_id: String
var title: String
var tint: Color
var counts: Array[int] = [0, 0, 0, 0]
var cards := 0
var special_count := 0
var specials: Array[Dictionary] = []
var role := 4
var origin: String
var exclusive: bool


func _init(actor: Dictionary) -> void:
	var hero := HeroState.from_dict(actor, 0)
	hero_id = hero.id
	title = hero.name.to_upper()
	tint = hero.color
	exclusive = actor.get("exclusive", false)
	var tags := RosterCatalog.teams(actor).slice(0, 2)
	if tags == ["Nicht zugeordnet"]:
		tags.clear()
	var pack := RosterCatalog.expansion(actor)
	if pack != "Nicht zugeordnet":
		tags.append(pack)
	origin = "   ·   ".join(tags).to_upper() if not tags.is_empty() else "HELD"
	var seen := {}
	for card: HeroCard in hero.deck.cards:
		cards += 1
		for i in SYMBOLS.size():
			counts[i] += card.symbols.count(SYMBOLS[i])
		if card.special_text.is_empty():
			continue
		special_count += 1
		var key := card.name + "\n" + card.special_text
		if not seen.has(key):
			seen[key] = {"title": card.name, "text": card.special_text, "copies": 0}
			specials.append(seen[key])
		seen[key].copies += 1
	var ranked := counts.duplicate()
	ranked.sort()
	if ranked[3] >= 6 and ranked[3] - ranked[2] >= 2:
		role = counts.find(ranked[3])


func grade(i: int) -> String:
	return GRADES[BANDS[i].bsearch(counts[i], false)]


func strength() -> String:
	if role == 4:
		return "Ausgewogen"
	return ["Starker Angriff", "Sehr mobil", "Viele Heldentaten", "Viele Joker"][role]


func total() -> int:
	return counts[0] + counts[1] + counts[2] + counts[3]
