class_name MasterPlanCard
extends RefCounted
## Schurkenkarte ("Masterplan"). Wird von oben nach unten abgearbeitet:
## 1. Bewegung  2. BAM!  3. Handlanger/Zivilisten platzieren  4. Spezialeffekt

const SPAWN_KEYS := ["left", "center", "right"]

var id := ""
var name := ""
var movement := ""
var movement_text := ""
var move := 0
var order: Array = []
var activate_all := false
var direction := 1  # 1 = im Uhrzeigersinn, -1 = gegen den Uhrzeigersinn
var bam := false
var special_before_spawn := false
## {"left": ["thug", "civilian"], "center": [...], "right": [...]}
## left = Ort gegen den Uhrzeigersinn neben dem Schurken, right = im Uhrzeigersinn.
var spawn: Dictionary = {}
var special_text := ""
var special_effects: Array = []
var art := ""


static func from_dict(d: Dictionary) -> MasterPlanCard:
	var c := MasterPlanCard.new()
	c.id = str(d.get("id", ""))
	c.name = str(d.get("name", c.id))
	c.movement = str(d.get("movement", ""))
	c.movement_text = str(d.get("movement_text", ""))
	c.move = int(d.get("move", 0))
	c.order = d.get("order", []).duplicate()
	c.activate_all = d.get("activate_all", false)
	c.direction = int(d.get("direction", 1))
	c.bam = bool(d.get("bam", false))
	c.special_before_spawn = d.get("special_before_spawn", false)
	c.spawn = d.get("spawn", {}).duplicate(true)
	var special: Dictionary = d.get("special", {})
	c.special_text = str(special.get("text", ""))
	c.special_effects = special.get("effects", []).duplicate(true)
	c.art = str(d.get("art", ""))
	return c


func spawn_text() -> String:
	var names := {"left": "links", "center": "Mitte", "right": "rechts"}
	var parts: PackedStringArray = []
	for key in SPAWN_KEYS:
		var arr: Array = spawn.get(key, [])
		if arr.is_empty():
			continue
		var t := 0
		var c := 0
		for tok in arr:
			if tok == Sym.THUG:
				t += 1
			elif tok == Sym.CIVILIAN:
				c += 1
		var sub: PackedStringArray = []
		if Sym.DOOMBOT in arr:
			sub.append("1 Doombot" if arr.count(Sym.DOOMBOT) == 1 else "%d Doombots" % arr.count(Sym.DOOMBOT))
		if t > 0:
			sub.append("%dH" % t)
		if c > 0:
			sub.append("%dZ" % c)
		parts.append("%s:%s" % [names[key], "+".join(sub)])
	return " ".join(parts)


func describe() -> String:
	var s := name + "\n" + (movement_text if movement != "" else "Bewegung %d" % move)
	if direction < 0 and movement.is_empty():
		s += " (gg. Uhrzeiger)"
	if bam:
		s += "  BAM!"
	var sp := spawn_text()
	if sp != "":
		s += "\n" + sp
	if special_text != "":
		s += "\n" + special_text
	return s
