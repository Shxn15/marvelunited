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
## The printed fields that were covered, in this order. The rules only count symbols; this
## remembers where they lie on the table (see covered()).
var placed: Array[int] = []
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


## The symbol of every printed field, from left to right.
func fields() -> Array[String]:
	var symbols: Array[String] = []
	for symbol: String in requirements:
		for i in int(requirements[symbol]):
			symbols.append(symbol)
	return symbols


## The fields with a symbol on them, in the order they were covered. `progress` decides how
## many: a rule may take symbols off again, and older saves do not know the places.
func covered() -> Array[int]:
	var symbols := fields()
	var left := progress.duplicate()
	var result: Array[int] = []
	for field: int in placed + Array(range(symbols.size())):
		if field < symbols.size() and field not in result and int(left[symbols[field]]) > 0:
			left[symbols[field]] -= 1
			result.append(field)
	return result


## Where the next `symbol` goes: the field the player chose, otherwise the first free one.
## -1 without a free field.
func next_field(symbol: String, chosen := -1) -> int:
	var symbols := fields()
	var taken := covered()
	for field: int in [chosen] + Array(range(symbols.size())):
		if field >= 0 and field < symbols.size() and symbols[field] == symbol and field not in taken:
			return field
	return -1


## Legt einen Marker / verursacht 1 Schaden. Gibt true zurueck, wenn die Bedrohung beseitigt ist.
func contribute(symbol: String, field := -1) -> bool:
	if not needs(symbol):
		return false
	if not henchman:
		var place := next_field(symbol, field)
		placed = covered()
		placed.append(place)
	progress[symbol] = int(progress[symbol]) + 1
	for k in requirements.keys():
		if int(progress[k]) < int(requirements[k]):
			return false
	cleared = true
	return true


## All tokens and damage come off again.
func restore() -> void:
	for symbol: String in progress:
		progress[symbol] = 0
	placed.clear()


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
