extends RefCounted
## WIP end-of-match summary (WipSettings.SUMMARY), shown in the game-over panel below
## the result and its reason: duration and totals, damage, K.O.s and cards per hero,
## the missions, and the saved statistics (MatchHistory): all matches and this team
## against this villain.


static func fill(box: VBoxContainer, game: GameController) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var data := MatchStats.summary(game)
	box.add_theme_constant_override("separation", 6)
	var totals := "DAUER %s   ·   %d HANDLANGER BESIEGT   ·   %d ZIVILISTEN GERETTET" % [
		duration(int(data.seconds)), int(data.thugs), int(data.rescued)]
	_text(box, totals, 18, TableStyle.PAPER, HudSkin.heading)
	_heading(box, "HELDEN")
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 26)
	table.add_theme_constant_override("v_separation", 2)
	box.add_child(table)
	for title in ["", "SCHADEN", "K.O.", "KARTEN"]:
		_text(table, title, 15, TableStyle.MUTED, HudSkin.heading)
	for row in data.heroes:
		var hero: HeroState = row.hero
		_text(table, hero.name.to_upper(), 19, hero.color.lightened(0.3), HudSkin.italic)
		for key in ["damage", "ko", "cards"]:
			_text(table, str(int(row[key])), 19, TableStyle.PAPER, HudSkin.count_font).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading(box, "MISSIONEN")
	for mission in data.missions:
		var state := "ERFÜLLT" if mission.complete else "%d / %d" % [int(mission.progress), int(mission.slots)]
		_text(box, "%s   %s" % [str(mission.name), state], 17, Color("#78f6b6") if mission.complete else TableStyle.PAPER, TableStyle.body_font)
	_heading(box, "STATISTIK")
	for line in history_lines(game):
		_text(box, line, 17, TableStyle.PAPER, TableStyle.body_font)


## The saved statistics: all matches, and this team against this villain.
static func history_lines(game: GameController) -> PackedStringArray:
	var rows := MatchHistory.load_history()
	if rows.is_empty():
		return PackedStringArray(["Noch keine gespeicherten Partien."])
	var team: Array = game.heroes.map(func(h: HeroState) -> String: return h.id)
	team.sort()
	var same := rows.filter(func(row: Dictionary) -> bool:
		var ids: Array = row.get("heroes", []).duplicate()
		ids.sort()
		return row.get("villain") == game.villain.id and ids == team)
	var wins := same.filter(func(row: Dictionary) -> bool: return row.get("won", false)).size()
	return PackedStringArray(["Alle Partien: " + MatchHistory.summary(rows),
		"Dieses Team gegen %s: %d %s in %d %s" % [game.villain.name, wins, "Sieg" if wins == 1 else "Siege",
			same.size(), "Partie" if same.size() == 1 else "Partien"]])


static func duration(seconds: int) -> String:
	var minutes := int(seconds / 60.0)
	if seconds >= 3600:
		return "%d H %02d MIN" % [int(seconds / 3600.0), minutes % 60]
	return "%d MIN %02d S" % [minutes, seconds % 60]


static func _heading(box: Control, title: String) -> void:
	var label := _text(box, title, 19, TableStyle.GOLD, HudSkin.heading)
	label.custom_minimum_size.y = 30
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


static func _text(parent: Control, text: String, size: int, color: Color, font: Font) -> Label:
	var label := TableStyle.title(text, size, color)
	label.add_theme_font_override("font", font)
	parent.add_child(label)
	return label
