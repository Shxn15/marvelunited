class_name MatchHistory
extends RefCounted
const PATH := "user://match_history_v1.dat"

static func load_history() -> Array:
	var f := FileAccess.open(PATH,FileAccess.READ)
	if f == null:
		return []
	var data = f.get_var(false)
	return data if data is Array else []

static func record(game: GameController, won: bool) -> void:
	var history := load_history()
	var id := str(game.initial_seed) + ":" + str(game.scenario.heroes) + ":" + game.villain.id
	if history.any(func(row): return row.id == id):
		return
	var heroes: Array = game.heroes.map(func(h): return h.id)
	var locations: Array = game.locations.map(func(loc): return loc.id)
	history.append({"id":id,"date":Time.get_datetime_string_from_system(),"heroes":heroes,"villain":game.villain.id,"locations":locations,"won":won,"seconds":int(game.elapsed_ms()/1000.0),"thugs":game.defeated_total,"rescued":game.rescued_total})
	var f := FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if f == null:
		push_warning("Statistik konnte nicht gespeichert werden.")
		return
	f.store_var(history,false)
	f.close()
	if DirAccess.rename_absolute(PATH+".tmp",PATH) != OK:
		push_warning("Statistik konnte nicht gespeichert werden.")

static func actor_name(db: Dictionary, id: String) -> String:
	return str(db.get(id,{}).get("name",id))

static func duration(seconds: int) -> String:
	return "%d h %02d min" % [int(seconds/3600.0),int(seconds/60.0)%60]

static func summary(rows: Array) -> String:
	var wins := rows.filter(func(r): return r.won).size()
	return "%d Partien · %d Siege · %d Niederlagen · %.0f %% Siegquote" % [rows.size(),wins,rows.size()-wins,100.0*wins/maxi(1,rows.size())]

static func show_dialog(parent: Node, db: ContentDB) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "STATISTIKEN · DEINE CHRONIK"
	dialog.ok_button_text = "Schließen"
	dialog.theme = TableStyle.theme()
	parent.add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(880,560)
	dialog.add_child(column)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)
	var history := load_history()
	var seconds := 0
	var thugs := 0
	var rescued := 0
	for row in history:
		seconds += int(row.seconds)
		thugs += int(row.thugs)
		rescued += int(row.rescued)
	_add_tab(tabs,"Übersicht",summary(history)+"\n\nSpielzeit: "+duration(seconds)+"\nHandlanger besiegt: "+str(thugs)+"\nZivilisten gerettet: "+str(rescued))
	_profile_tab(tabs,db,history,true)
	_profile_tab(tabs,db,history,false)
	var chronicle := PackedStringArray()
	var reversed := history.duplicate()
	reversed.reverse()
	for row in reversed:
		var team := PackedStringArray()
		for id in row.heroes:
			team.append(actor_name(db.heroes,id))
		var places := PackedStringArray()
		for id in row.locations:
			places.append(actor_name(db.locations,id))
		chronicle.append("%s · %s · %s\n%s gegen %s\n%s" % [row.date,"Sieg" if row.won else "Niederlage",duration(int(row.seconds)),", ".join(team),actor_name(db.villains,row.villain),", ".join(places)])
	_add_tab(tabs,"Chronik","\n\n".join(chronicle) if not chronicle.is_empty() else "Noch keine abgeschlossenen Partien.")
	var matrix := VBoxContainer.new()
	matrix.name = "Helden × Schurken"
	tabs.add_child(matrix)
	var select_hero := OptionButton.new()
	matrix.add_child(select_hero)
	var ids := db.heroes.keys()
	for id in ids:
		select_hero.add_item(actor_name(db.heroes,id))
	var matrix_text := RichTextLabel.new()
	matrix_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	matrix.add_child(matrix_text)
	var refresh := func(index: int):
		if index < 0 or index >= ids.size():
			return
		var hero = ids[index]
		var lines := PackedStringArray()
		for villain in db.villains:
			var wins := history.filter(func(r): return r.won and r.villain == villain and hero in r.heroes).size()
			lines.append(("%d Siege" % wins if wins > 0 else "Noch nicht besiegt")+" · "+actor_name(db.villains,villain))
		matrix_text.text = "\n".join(lines)
	select_hero.item_selected.connect(refresh)
	if not ids.is_empty():
		refresh.call(0)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

static func _add_tab(tabs: TabContainer, title: String, contents: String) -> void:
	var label := RichTextLabel.new()
	label.name = title
	label.text = contents
	label.add_theme_font_size_override("normal_font_size",20)
	tabs.add_child(label)


static func _profile_tab(tabs: TabContainer, db: ContentDB, history: Array, is_hero: bool) -> void:
	var page := VBoxContainer.new()
	page.name = "Helden" if is_hero else "Schurken"
	tabs.add_child(page)
	var actors: Dictionary = db.heroes if is_hero else db.villains
	var ids := actors.keys()
	ids.sort_custom(func(a,b): return actor_name(actors,a).nocasecmp_to(actor_name(actors,b)) < 0)
	var select_actor := OptionButton.new()
	page.add_child(select_actor)
	for id in ids:
		select_actor.add_item(actor_name(actors,id))
	var body := RichTextLabel.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size",20)
	page.add_child(body)
	var refresh := func(index: int):
		if index < 0 or index >= ids.size():
			return
		var id = ids[index]
		var rows := history.filter(func(r): return id in r.heroes if is_hero else r.villain == id)
		var lines := PackedStringArray([actor_name(actors,id),summary(rows),""])
		if is_hero:
			lines.append("Besiegte Schurken")
			for villain in db.villains:
				var wins := rows.filter(func(r): return r.won and r.villain == villain).size()
				if wins > 0:
					lines.append("%s · %d Siege" % [actor_name(db.villains,villain),wins])
		else:
			lines.append("Helden mit einem Sieg gegen diesen Schurken")
			for hero in db.heroes:
				var wins := rows.filter(func(r): return r.won and hero in r.heroes).size()
				if wins > 0:
					lines.append("%s · %d Siege" % [actor_name(db.heroes,hero),wins])
		if lines.size() == 4:
			lines.append("Noch keine Siege.")
		body.text = "\n".join(lines)
	select_actor.item_selected.connect(refresh)
	if not ids.is_empty():
		refresh.call(0)
