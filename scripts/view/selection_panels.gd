class_name SelectionPanels
extends CanvasLayer
## Shared state of the selection screen plus its panels: the location pool dialog
## with hover previews, the hero index and the card gallery pages.

const HeroVisibility := preload("res://scripts/view/hero_visibility.gd")
const LocationPoolView := preload("res://scripts/view/location_pool_view.gd")
const GalleryPages := preload("res://scripts/view/gallery_pages.gd")
const SelectionLayout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const GalleryScreen := preload("res://scripts/view/gallery/gallery_screen.gd")
const Portrait := preload("res://scripts/view/portrait_button.gd")
const Brand := preload("res://scripts/view/brand.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")

var _sizes := {}
var _db: ContentDB
var _start: Callable
var _count := 2
var _selected: Array = []
var _villain := "ultron"
var _tiles: Dictionary = {}
var _foes: Dictionary = {}
var _status: Label
var _play: Button
var _random: Button
var _hero_page: Control
var _foe_page: Control
var _next: Button
var _back: Button
var _choosing_foe := false
## What the selection was opened for (menu_flow.gd): "play", "training" or "gauntlet".
var _mode := "play"
## Campaign team choice: called by WEITER instead of opening the villain step.
var _team_return := Callable()
var _training: Button
var _session: ReleaseSessionService
var _foe_name: Label
var _foe_health: Label
var _gallery: Control
var _wiki_profiles: Dictionary = {}
var _page: Control
var _return_focus: Control

const HERO_TILE := Vector2(78,106)
const HERO_STEP := Vector2(85,114)
const HERO_COLS := 5
const HERO_BUFFER := 1

var _hero_ids: Array = []
var _hero_scroll: ScrollContainer
var _hero_content: Control
var _hero_first := -1
var _hero_last := -1

const MenuPreviewCache := preload("res://scripts/view/menu_preview_cache.gd")

var _previews := MenuPreviewCache.new()
var _location_previews_ready := false
var _location_images: Dictionary = {}
var _location_statuses: Dictionary = {}
var _location_search: LineEdit
var _location_expansion: OptionButton
var _location_state_filter: OptionButton
var _location_preview: TextureRect
var _location_preview_title: Label
var _location_preview_text: Label
var _location_empty: Label
var _hover_id := ""
var _hover_deadline := 0
var _hover_request_path := ""
var _hover_request_id := ""
var _menu_started_ms := 0
var _menu_reported := false
var _portraits_reported := false
var _foe_ids: Array = []
var _foe_scroll: ScrollContainer
var _foe_content: Control
var _foe_first := -1
var _foe_last := -1
var _gallery_pending: Array[Dictionary] = []
var _launching := false
var _catalog := RosterCatalog.new()
var _hidden_heroes: Array = []
## Heroes the campaign in progress does not allow yet (Phoenix Five).
var _banned_heroes: Array = []
var hero_visibility_path := "user://hero_visibility.cfg"
var _hero_search: LineEdit
var _foe_search: LineEdit
var _team_filter: OptionButton
var _pack_filter: OptionButton
var _sort_filter: OptionButton
var _hero_favorites: Button
var _foe_favorites: Button
var _hero_empty: Label
var _foe_empty: Label
var _foe_status: Label
var _locations_button: Button
var _location_dialog: AcceptDialog
var _location_count_label: Label
var _location_checks: Dictionary = {}
var _excluded_locations: Array = []


func _categories(by_team: bool) -> Array:
	var result: Array = []
	for actor in _db.heroes.values():
		var tags: Array = RosterCatalog.teams(actor) if by_team else [RosterCatalog.expansion(actor)]
		for tag in tags:
			if not result.has(tag):
				result.append(tag)
	result.sort()
	return result


func _clear_tiles(tiles: Dictionary,parent: Control) -> void:
	for id in tiles.keys():
		var tile: Portrait = tiles[id]
		parent.remove_child(tile)
		tile.queue_free()
	tiles.clear()


## Identical row-major rails, including an offscreen buffer on each side.
func _grid_size(count: int) -> Vector2:
	if count <= 0:
		return Vector2.ZERO
	var end := _grid_position(HERO_COLS * ceili(float(count) / HERO_COLS) - 1)
	return end + HERO_TILE + _grid_position(0)


func _grid_window(scroll: ScrollContainer, count: int) -> Vector2i:
	return SelectionLayout.hero_window(float(scroll.scroll_vertical), scroll.size.y,
		count, _grid_position(0).y, HERO_STEP.y, HERO_COLS, HERO_BUFFER)


func _grid_position(index: int) -> Vector2:
	var cell := Vector2(index % HERO_COLS, floori(float(index) / HERO_COLS))
	return Vector2.ONE * 6.0 + cell * HERO_STEP


## Location settings are independent of hero filters and apply only to new games.
func _open_location_pool() -> void:
	if _gallery or _launching or is_instance_valid(_location_dialog):
		return
	var ui := LocationPoolView.build(self, _db, _enable_all_locations, _set_location_enabled, _show_location_hover, _leave_location_hover, _filter_locations, _close_location_pool)
	_location_dialog = ui.dialog
	_location_search = ui.search
	_location_expansion = ui.expansion
	_location_state_filter = ui.state_filter
	_location_count_label = ui.count_label
	_location_empty = ui.empty_label
	_location_preview_title = ui.preview_title
	_location_preview = ui.preview_image
	_location_preview_text = ui.preview_text
	_location_checks = ui.checks
	_location_images = ui.images
	_location_statuses = ui.statuses
	_clear_location_hover()
	if _location_previews_ready:
		_publish_location_previews()
	_refresh_location_pool()
	_location_dialog.popup_centered(Vector2i(1220, 650))
	# Its text knows only now how wide it is; before that it made the window taller than the screen.
	await get_tree().process_frame
	if is_instance_valid(_location_dialog):
		_location_dialog.reset_size()
		_location_dialog.move_to_center()


func _enable_all_locations() -> void:
	_excluded_locations.clear()
	_save_location_pool()
	_refresh_location_pool()


func _publish_location_previews() -> void:
	for id in _location_images:
		_location_images[id].texture = _previews.texture("location", str(id))


func _filter_locations() -> void:
	if not is_instance_valid(_location_dialog):
		return
	var query := _location_search.text.strip_edges().to_lower()
	var expansion := _location_expansion.get_item_text(_location_expansion.selected)
	var visible_count := 0
	for id in _location_checks:
		var entry: Dictionary = _db.locations[id]
		var enabled := not _excluded_locations.has(id)
		var matches := LocationPoolView.matches_filter(entry, str(id), query, expansion, _location_expansion.selected, _location_state_filter.selected, enabled)
		_location_checks[id].visible = matches
		if matches:
			visible_count += 1
		elif _hover_id == id:
			_clear_location_hover()
	_location_empty.visible = visible_count == 0


func _show_location_hover(id: String) -> void:
	if not is_instance_valid(_location_dialog) or not _db.locations.has(id):
		return
	if _hover_id == id:
		return
	_hover_id = id
	_hover_deadline = Time.get_ticks_msec() + 120
	var entry: Dictionary = _db.locations[id]
	_location_preview_title.text = str(entry.get("name", id))
	_location_preview_text.text = str(entry.get("end_of_turn", {}).get("text", ""))
	_location_preview.texture = null


func _leave_location_hover(id: String) -> void:
	if _hover_id == id:
		_clear_location_hover()


func _clear_location_hover() -> void:
	_hover_id = ""
	_hover_deadline = 0
	if is_instance_valid(_location_preview):
		_location_preview.texture = null
		_location_preview_title.text = "ORTSVORSCHAU"
		_location_preview_text.text = "Fahre mit der Maus über einen Ort, um die Originalkarte zu lesen."


func _pump_location_hover() -> void:
	if not _hover_request_path.is_empty():
		var status := ResourceLoader.load_threaded_get_status(_hover_request_path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var texture := ResourceLoader.load_threaded_get(_hover_request_path) as Texture2D
			if _hover_id == _hover_request_id and is_instance_valid(_location_preview):
				_location_preview.texture = texture
		_hover_request_path = ""
		_hover_request_id = ""
	if _hover_id.is_empty() or _hover_deadline == 0 or Time.get_ticks_msec() < _hover_deadline:
		return
	if not is_instance_valid(_location_preview):
		return
	if _location_preview.texture != null:
		_hover_deadline = 0
		return
	var path := str(_db.locations[_hover_id].get("texture", ""))
	if _previews.has_pending(path):
		return
	_hover_deadline = 0
	if not path.is_empty() and ResourceLoader.exists(path):
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_hover_request_path = path
			_hover_request_id = _hover_id


func _close_location_pool() -> void:
	_clear_location_hover()
	_location_checks.clear()
	_location_images.clear()
	_location_statuses.clear()
	_location_count_label = null
	if is_instance_valid(_location_dialog):
		_location_dialog.queue_free()
	_location_dialog = null
	_location_preview = null


func _set_location_enabled(enabled: bool, id: String) -> void:
	if LocationPool.set_enabled(_db, _excluded_locations, id, enabled):
		_save_location_pool()
	_refresh_location_pool()


func _save_location_pool() -> void:
	if not LocationPool.save_excluded(_excluded_locations):
		push_warning("Ortsauswahl konnte nicht gespeichert werden.")


func _refresh_location_pool() -> void:
	var count := LocationPool.enabled_ids(_db, _excluded_locations).size()
	var required := LocationPool.required_count(_db)
	if is_instance_valid(_locations_button):
		_locations_button.text = "ORTE  %d/%d" % [count, LocationPool.enabled_ids(_db, []).size()]
	if is_instance_valid(_location_count_label):
		_location_count_label.text = "%d von %d aktiv" % [count, LocationPool.enabled_ids(_db, []).size()]
	for id in _location_checks:
		var check: Button = _location_checks[id]
		var enabled := not _excluded_locations.has(id)
		check.set_pressed_no_signal(enabled)
		check.disabled = enabled and count <= required
		var image: TextureRect = _location_images[id]
		image.modulate = Color.WHITE if enabled else Color(0.45, 0.45, 0.45, 0.75)
		var status: Label = _location_statuses[id]
		status.text = "✓ AKTIV" if enabled else "– INAKTIV"
		status.add_theme_color_override("font_color", Color("#17623c") if enabled else Color("#7b2941"))
	if is_instance_valid(_location_dialog):
		_filter_locations()


## The gallery grid (heroes, or villains with villains = true).
func _open_hero_index(villains := false) -> void:
	if _gallery or _launching:
		return
	_open_gallery_screen().browse(villains)


## One character's gallery page, opened from the selection (ZURÜCK closes it).
func _open_gallery(id: String, tab_index := 0) -> void:
	if _gallery or _launching:
		return
	_open_gallery_screen().open(id, tab_index, false)


func _open_gallery_screen() -> Control:
	_return_focus = get_viewport().gui_get_focus_owner()
	get_child(0).hide()
	var screen := GalleryScreen.new()
	add_child(screen)
	screen.setup(self)
	_gallery = screen
	return screen


func _show_page(actor: Dictionary, tab: int, hero: bool) -> void:
	GalleryPages.show_page(_page, _gallery_pending, _wiki_profiles, _count, _load_gallery_texture, actor, tab, hero)


func _load_gallery_texture(path: String) -> Texture2D:
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


func _pump_gallery() -> void:
	if not _gallery or _gallery_pending.is_empty():
		return
	# At most one full card per frame; switching tabs cancels unneeded work.
	var job: Dictionary = _gallery_pending.pop_front()
	var view: Control = job.view
	var loader: Callable = job.loader
	if is_instance_valid(view):
		view.set("texture", loader.call())


func _close_gallery() -> void:
	_gallery_pending.clear()
	if is_instance_valid(_gallery):
		_gallery.hide()
		_gallery.queue_free()
	_gallery = null
	_page = null
	get_child(0).show()
	if is_instance_valid(_return_focus):
		_return_focus.grab_focus()
