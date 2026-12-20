class_name ThreatCard
extends RefCounted
## Bedrohungskarte des Schurken, liegt auf einem Ort und verdeckt dessen Zugende-Effekt.
## Zwei Arten:
##  - Scherge (henchman = true): hat Lebenspunkte, wird durch Angriff besiegt
##    (intern: requirements = {"attack": HP}).
##  - Sonstige: wird durch Ablegen von Aktionsmarkern beseitigt
##    (Standard: 3x Heldentat, aber beliebige Kombinationen moeglich).
##
## trigger: wann die Effekte ausgeloest werden
##   "bam"             - wenn ein BAM! des Masterplans ausgeloest wird
##   "villain_arrives" - wenn der Schurke seine Bewegung hier beendet
##   "hero_starts"     - wenn ein Held hier seinen Zug beginnt
##   "constant"        - dauerhafter Effekt, umgesetzt ueber "passives"
## passives: Kennungen fuer Dauereffekte, z.B. "villain_invulnerable", "no_draw_here"

var id := ""
var name := ""
var henchman := false
var heroic_cost := 0
var required_mission := ""
var points := 5
var requirements: Dictionary = {}
var progress: Dictionary = {}
var trigger := "constant"
var text := ""
var effects: Array = []
var passives: Array = []
var cleared := false
var art := ""


## health: a number, or {"base": b, "per_hero": p} for b + p × heroes (Henchmen like
## Avalanche: "#heroes + 2"). hero_count 0 counts only the base.
static func from_dict(d: Dictionary, hero_count := 0) -> ThreatCard:
	var t := ThreatCard.new()
	t.id = str(d.get("id", ""))
	t.name = str(d.get("name", t.id))
	t.required_mission = str(d.get("required_mission", ""))
	t.points = int(d.get("points", 5))
	t.heroic_cost = int(d.get("heroic_cost", 0))
	t.henchman = bool(d.get("henchman", false))
	if t.henchman:
		t.requirements = {Sym.ATTACK: health_for(d.get("health", 1), hero_count)}
	else:
		t.requirements = d.get("requirements", {Sym.HEROIC: 3}).duplicate()
	for k in t.requirements.keys():
		t.progress[k] = 0
	t.trigger = str(d.get("trigger", "constant"))
	t.text = str(d.get("text", ""))
	t.effects = d.get("effects", []).duplicate(true)
	t.passives = d.get("passives", []).duplicate()
	t.art = str(d.get("art", ""))
	return t


static func health_for(value: Variant, hero_count: int) -> int:
	if value is Dictionary:
		return maxi(1, int(value.get("base", 0)) + int(value.get("per_hero", 0)) * hero_count)
	return int(value)


func is_active() -> bool:
	return not cleared


func needs(symbol: String) -> bool:
	return is_active() and requirements.has(symbol) and int(progress[symbol]) < int(requirements[symbol])


## Legt einen Marker / verursacht 1 Schaden. Gibt true zurueck, wenn die Bedrohung beseitigt ist.
func contribute(symbol: String) -> bool:
	if not needs(symbol):
		return false
	progress[symbol] = int(progress[symbol]) + 1
	for k in requirements.keys():
		if int(progress[k]) < int(requirements[k]):
			return false
	cleared = true
	return true


func remaining_health() -> int:
	return int(requirements.get(Sym.ATTACK, 0)) - int(progress.get(Sym.ATTACK, 0))


func progress_text() -> String:
	if henchman:
		return "LP %d/%d" % [remaining_health(), int(requirements[Sym.ATTACK])]
	var parts: PackedStringArray = []
	for k in requirements.keys():
		parts.append("%s %d/%d" % [Sym.label(k), int(progress[k]), int(requirements[k])])
	return ", ".join(parts)


func trigger_text() -> String:
	match trigger:
		"bam":
			return "BAM!"
		"placed":
			return "Beim Auslegen"
		"hero_starts":
			return "Zugbeginn"
		"villain_arrives":
			return "Schurke kommt an"
		_:
			return "Dauerhaft"
