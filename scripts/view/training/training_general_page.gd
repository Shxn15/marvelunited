extends RefCounted
## General tab of the training room: switches that apply to the whole match.

const Kit := preload("res://scripts/view/training/training_kit.gd")


static func build(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var box := Kit.section(body, "SCHURKE")
	var off := Kit.check("Schurkenzüge deaktivieren", not g.training_villain_turns,
		func(on: bool): room.send({"kind": "villain_turns", "on": not on}))
	box.add_child(off)
	box.add_child(Kit.note("Aus: Der Schurke spielt wie in einer normalen Partie nach je %d Heldenkarten seinen Masterplan (mit Countdown oben links). An: Er spielt nur, wenn du im Schurken-Tab SCHURKENZUG JETZT drückst." % g.effective_villain_interval()))
	var turns := Kit.section(body, "ZUGREIHENFOLGE")
	var group: Array = []
	for h in g.heroes:
		var hero_index: int = h.index
		var looped: bool = g.training_loop_hero == h.index
		group.append(Kit.check("Loop: nur %s ist am Zug" % h.name, looped,
			func(on: bool): room.send({"kind": "loop", "hero": hero_index, "on": on})))
		turns.add_child(group.back())
	turns.add_child(Kit.note("Mit Loop ist nach jedem Zug wieder derselbe Held dran. Ohne Haken gilt die normale Reihenfolge."))
	var info := Kit.section(body, "TRAINING")
	info.add_child(Kit.note("Alles andere läuft wie in einer normalen Partie: Animationen, Fenster, BAM!, Missionen und Rückgängig im eigenen Zug. Die Taste T blendet dieses Fenster ein und aus."))
