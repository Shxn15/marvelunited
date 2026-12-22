class_name Sym
extends RefCounted
## Zentrale Konstanten fuer Aktionssymbole und Marker.
## Neue Symbole/Marker hier eintragen (Label + Farbe), dann in den Daten nutzen.

const MOVE := "move"
const ATTACK := "attack"
const HEROIC := "heroic"
const WILD := "wild"

## Symbole, die als konkrete Aktion ausgefuehrt werden koennen (Joker ersetzt eines davon).
const ACTIONS := [MOVE, ATTACK, HEROIC]
const ALL := [MOVE, ATTACK, HEROIC, WILD]

const CIVILIAN := "civilian"
const THUG := "thug"
const DOOMBOT := "doombot"

const LABELS := {
	"crisis": "Krise",
	MOVE: "Bewegung",
	ATTACK: "Angriff",
	HEROIC: "Heldentat",
	WILD: "Joker",
	CIVILIAN: "Zivilist",
	THUG: "Handlanger",
	DOOMBOT: "Doombot",
}

const COLORS := {
	MOVE: Color("#4caf50"),
	ATTACK: Color("#e53935"),
	HEROIC: Color("#fbc02d"),
	WILD: Color("#ab47bc"),
	CIVILIAN: Color("#53c5ff"),
	THUG: Color("#ff4840"),
	DOOMBOT: Color("#45bc70"),
}


static func label(s: String) -> String:
	return LABELS.get(s, s)


static func color(s: String) -> Color:
	return COLORS.get(s, Color.WHITE)


static func bb(s: String) -> String:
	## BBCode-Darstellung eines Symbols fuer RichTextLabels.
	return "[color=#%s]%s[/color]" % [color(s).to_html(false), label(s)]


static func list_text(symbols: Array) -> String:
	if symbols.is_empty():
		return "-"
	var parts: PackedStringArray = []
	for s in symbols:
		parts.append(label(s))
	return " + ".join(parts)


static func dict_text(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in d.keys():
		if int(d[k]) > 0:
			parts.append("%dx %s" % [int(d[k]), label(k)])
	return ", ".join(parts) if not parts.is_empty() else "-"
