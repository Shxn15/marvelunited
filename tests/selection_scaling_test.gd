extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var db := ContentDB.new()
	db.load_all()
	for i in 200:
		var id := "synthetic_%03d" % i
		db.heroes[id] = {"id":id,"name":"Testheld %d" % i}
	var selection := preload("res://scripts/view/hero_selection.gd").new()
	root.add_child(selection)
	selection.setup(db, func(_ids): pass)
	selection.set_process(false)
	await process_frame
	await process_frame
	assert(selection._hero_ids.size() >= 207)
	assert(selection._tiles.size() <= 30)
	var first: String = selection._hero_ids[0]
	selection._toggle(first)
	assert(selection._tiles[first].chosen)
	selection._hero_scroll.scroll_horizontal = int(selection._hero_scroll.get_h_scroll_bar().max_value)
	await process_frame
	selection._refresh_visible_heroes()
	var last: String = selection._hero_ids.back()
	assert(selection._tiles.has(last))
	assert(not selection._tiles.has(first))
	assert(selection._tiles.size() <= 30)
	selection._toggle(last)
	assert(selection._selected == [first,last])
	selection._hero_scroll.scroll_horizontal = 0
	await process_frame
	selection._refresh_visible_heroes()
	assert(selection._tiles[first].chosen)
	assert(selection._tiles[first].order == 1)
	selection._choose_random()
	assert(selection._selected.size() == 2 and selection._selected[0] != selection._selected[1])
	var chosen: Array = selection._selected.duplicate()
	selection._choose_random()
	assert(selection._selected == chosen)
	assert(selection._tiles.size() <= 30)
	selection.free()
	print("SELECTION_SCALING_OK")
	quit()
