extends RefCounted
## Dev Tools tab of the training room: one button for every window and event of the game. It
## shows at the table at once; afterwards the training match goes on where it was (Rehearsal,
## played by DevStage).

const Kit := preload("res://scripts/view/training/training_kit.gd")
const COLUMNS := 3
## [caption, what it shows]
const LABELS := {
	"location": ["ORT WÄHLEN", "Wo einen Zivilisten hinzufügen?"],
	"hero": ["HELD WÄHLEN", "Welcher Held zieht 1 Karte?"],
	"question": ["WAS MÖCHTEST DU TUN?", "Frage mit drei Antworten"],
	"token": ["MARKER WÄHLEN", "Einen Marker nehmen und an einen anderen Ort legen"],
	"threat": ["BEDROHUNG WÄHLEN", "Welche Bedrohung sofort beseitigen?"],
	"enemy": ["GEGNER WÄHLEN", "Spezialangriff mit mehreren Zielen"],
	"crisis": ["KRISENMARKER", "Wer erhält einen Krisenmarker?"],
	"discard": ["KARTEN ABWERFEN", "2 Schaden: zwei Handkarten abwerfen"],
	"swap": ["KARTENTAUSCH", "Handkarte gegen eine Karte der Storyline tauschen"],
	"prevent": ["HANDLANGER AUFHALTEN", "Einen Handlanger durchlassen oder Schaden nehmen"],
	"end_turn": ["WARNUNG AM ZUGENDE", "Zug beenden, obwohl noch Symbole übrig sind"],
	"hero_banner": ["ZUGBANNER HELD", "Der nächste Held ist am Zug"],
	"villain_banner": ["ZUGBANNER SCHURKE", "Der Schurke ist am Zug"],
	"plan": ["SCHURKENZUG", "Die nächste Masterplan-Karte mit allem, was sie auslöst"],
	"bam": ["BAM!", "BAM! des Schurken und aller Bedrohungen"],
	"overflow": ["ÜBERLAUF", "Ein Marker kommt an einen vollen Ort"],
	"knock_out": ["K.O.", "Der Held am Zug verliert die letzte Handkarte"],
	"mission": ["MISSION ERFÜLLT", "Der letzte Marker einer Mission, mit Belohnung"],
	"final_blow": ["LETZTER TREFFER", "Zeitlupe beim Sieg über den Schurken"],
	"win": ["SIEG", "Endbildschirm nach einem Sieg"],
	"loss": ["NIEDERLAGE", "Endbildschirm nach einer Niederlage"],
}


static func build(room: TrainingRoom, body: VBoxContainer) -> void:
	var choices := Kit.section(body, "ENTSCHEIDUNGEN")
	choices.add_child(Kit.note("Das Fenster erscheint sofort am Tisch, und du kannst es wirklich benutzen. Nach dem Test steht alles wieder wie vorher."))
	_grid(room, choices, Rehearsal.CHOICES)
	var events := Kit.section(body, "EREIGNISSE")
	events.add_child(Kit.note("TEST BEENDEN oben oder die Taste T bricht einen Test ab."))
	_grid(room, events, Rehearsal.EVENTS)


static func _grid(room: TrainingRoom, parent: Control, kinds: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	for kind: String in kinds:
		var caption: String = LABELS[kind][0]
		var b := Kit.button(caption, "paper", TableStyle.fit(caption, HudSkin.heading, 17, 156))
		b.name = "Dev_" + kind
		b.custom_minimum_size = Vector2(210, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var reason := Rehearsal.blocked(room.game, kind)
		b.tooltip_text = LABELS[kind][1] if reason.is_empty() else reason
		b.disabled = not reason.is_empty() or room.game.is_busy()
		b.pressed.connect(func() -> void: room.test_requested.emit(kind))
		grid.add_child(b)
