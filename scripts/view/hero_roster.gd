class_name HeroRoster
extends SelectionPanels
## Who plays against whom: the team in the order of its turns, the opponent, and the lists to choose
## them from with their filters, favourites and hidden heroes. Only the choices; what is seen of them
## is selection/selection_screen.gd, and the phone remote (tv/controller_view.gd) uses them as well.

## Something is chosen, or a list has changed.
signal roster_changed
signal tv_requested

const HeroVisibility := preload("res://scripts/view/hero_visibility.gd")
const SoloMode := preload("res://scripts/core/solo_mode.gd")

## A Commander match has five places here: the hero, then the four helpers.
const COMMANDER := CommanderMode.HELPERS + 1

## The cards of the helpers and the Battle Plans.
var helping := HelperChoice.new()
## What is settled before a match in which a player leads the villain.
var dealing := VillainDeal.new()
var filters := {"hero": RosterFilter.new(), "villain": RosterFilter.new()}
var hero_visibility_path := "user://hero_visibility.cfg"
var _selected: Array = []
var _villain := "ultron"
## The place on the table that is filled next.
var _turn := 0
## The opponent is chosen, not the team.
var _choosing_foe := false
## What the selection was opened for (menu/menu_flow.gd): "play", "training" or a campaign.
var _mode := "play"
var _catalog := RosterCatalog.new()
var _hidden_heroes: Array = []
## Heroes the campaign in progress does not allow yet (Phoenix Five).
var _banned_heroes: Array = []
## Hero -> how often he was played, for the order of the band.
var _played := {}


# ---------------------------------------------------------------- the lists

func actors(kind: String) -> Dictionary:
	return _db.heroes if kind == "hero" else _db.villains


## Everybody the filters leave, in their order.
func list_of(kind: String) -> Array:
	return _available(kind, filters[kind])


## Everybody who can be chosen, by name and without the filters of the PC, for the phone.
func standing(kind: String) -> Array:
	return _available(kind, RosterFilter.new())


func _available(kind: String, by: RosterFilter) -> Array:
	var ids := _catalog.filtered(actors(kind), kind, by)
	return ids.filter(func(id: String) -> bool: return not (_unavailable(id) or not _helps(id) if kind == "hero" else _on_both_sides(id) or (villain_led() and not SuperVillain.fits(_db.villains[id]))))


func commander() -> bool:
	return _count == COMMANDER


## Super Villain: one of the players leads the opponent. Only in an ordinary match.
func villain_led() -> bool:
	return _mode == "play" and RulesBoard.holds(challenges().get(SuperVillain.KIND, false))


## How many heroes the villain counts.
func team_size() -> int:
	return CommanderMode.TEAM if commander() else _count


## Whether this hero can come to the place whose turn it is: not everybody has enough cards for a helper.
func _helps(id: String) -> bool:
	return not commander() or turn() == 0 or CommanderMode.can_help(_db.heroes[id])


## Nobody is hero and villain in the same match (data: "hero_ids" of a villain).
func _on_both_sides(villain: String) -> bool:
	return _db.villains[villain].get("hero_ids", []).any(func(id: String) -> bool: return id in _selected)


## Another opponent steps in for one who is now in the team, or whom no player can lead.
func _part_sides() -> void:
	if _db.villains.has(_villain) and (_on_both_sides(_villain) or (villain_led() and not SuperVillain.fits(_db.villains[_villain]))):
		var others := standing("villain")
		if not others.is_empty():
			_villain = str(others.pick_random())


## The same for the band: favourites first, then who is played most.
func band_of(kind: String) -> Array:
	return list_of(kind) if filters[kind].order > 0 else _by_liking(kind, list_of(kind))


## Everybody for the phones, in the order of the band.
func liked_first(kind: String) -> Array:
	return _by_liking(kind, standing(kind))


func _by_liking(kind: String, ids: Array) -> Array:
	var weight := {}
	for i in ids.size():
		weight[ids[i]] = i - 100000 * int(_catalog.is_favorite(kind, ids[i])) - 1000 * int(_played.get(kind + ":" + ids[i], 0))
	ids.sort_custom(func(a: String, b: String) -> bool: return weight[a] < weight[b])
	return ids


## All heroes with this name, also the hidden ones.
func everybody() -> Array:
	return _catalog.sorted_ids(_db.heroes, "hero", filters.hero.query, "", "", false, 0)


func _count_matches() -> void:
	for row: Dictionary in MatchStats.normalize(MatchHistory.load_history()):
		for id: String in row.heroes:
			_played["hero:" + id] = int(_played.get("hero:" + id, 0)) + 1
		var foe := "villain:" + str(row.villain)
		_played[foe] = int(_played.get(foe, 0)) + 1


func filter_changed(_kind: String) -> void:
	_refresh()


func _favorite(kind: String, id: String) -> void:
	if _launching or id.is_empty() or (kind != "hero" and _db.villains[id].get("campaign_only", false)):
		return
	_catalog.toggle_favorite(kind, id)
	_refresh()


## Hidden by the player or not yet allowed by the running campaign.
func _unavailable(id: String) -> bool:
	return _hidden_heroes.has(id) or _banned_heroes.has(id)


func set_banned(ids: Array) -> void:
	if ids == _banned_heroes:
		return
	_banned_heroes = ids.duplicate()
	for id: String in ids:
		_selected.erase(id)
	_refresh()


func _set_hero_visible(on: bool, id: String) -> void:
	if on:
		_hidden_heroes.erase(id)
	elif not _hidden_heroes.has(id):
		_hidden_heroes.append(id)
		_selected.erase(id)
	_keep_hidden()


func _show_all_heroes() -> void:
	_hidden_heroes.clear()
	_keep_hidden()


func _keep_hidden() -> void:
	if not HeroVisibility.save_hidden(hero_visibility_path, _hidden_heroes):
		push_warning("Heldenauswahl konnte nicht gespeichert werden.")
	_refresh()


# ---------------------------------------------------------------- the team

## The place that is filled next; a free one as long as there is one.
func turn() -> int:
	return clampi(mini(_turn, _selected.size()), 0, _count - 1)


## A click on a figure: the next hero comes to its place.
func take_turn(place: int) -> void:
	if _launching or place >= _count:
		return
	_sound()
	_turn = place
	_refresh()


## A hero for the place whose turn it is. Whoever stands somewhere else already changes places with
## the one there; on his own place, or while another is free, he leaves the table.
func pick(id: String) -> void:
	if _launching or _gallery or not _db.heroes.has(id) or _unavailable(id) or not _helps(id):
		return
	var place := turn()
	var now := _selected.find(id)
	if now > 0 and place == 0 and commander() and not CommanderMode.can_help(_db.heroes[_selected[0]]):
		return
	if now < 0 and place >= _selected.size():
		_toggle(id)
		return
	var leaves := now >= 0 and (now == place or place >= _selected.size())
	_sound("click" if leaves else "pawn_set")
	if now < 0:
		_selected[place] = id
		_turn = (place + 1) % _count
	elif leaves:
		_selected.erase(id)
		_turn = _selected.size()
	else:
		_selected[now] = _selected[place]
		_selected[place] = id
		_turn = (place + 1) % _count
	_refresh()


## Into the team behind the others, or out of it.
func _toggle(id: String) -> void:
	if _launching or _gallery or not _db.heroes.has(id):
		return
	if _selected.has(id):
		_selected.erase(id)
		_sound()
	elif _selected.size() >= _count or _unavailable(id):
		return
	else:
		_selected.append(id)
		_sound("pawn_set")
	_turn = _selected.size() % _count
	_refresh()


func _set_count(n: int) -> void:
	if _launching or not size_open(n):
		return
	_count = n
	if commander():
		# Whoever cannot help makes room; the first hero stays the main one.
		_selected = _selected.slice(0, 1) + _selected.slice(1).filter(func(id: String) -> bool: return CommanderMode.can_help(_db.heroes[id]))
	while _selected.size() > _count:
		_selected.pop_back()
	_turn = _selected.size() % _count
	_refresh()


## S.H.I.E.L.D. solo always has three heroes.
func size_open(n: int) -> bool:
	if n == COMMANDER and _mode != "play":
		return false
	return not SoloMode.chosen(_db.scenario) or n == SoloMode.HEROES


func team_ready() -> bool:
	return _selected.size() == _count and (not commander() or _selected.slice(1).all(func(id: String) -> bool: return helping.full(_db, id)))


## Somebody from the list who is not in the team, for the place whose turn it is.
func _choose_random() -> void:
	var free := list_of("hero").filter(func(id: String) -> bool: return not _selected.has(id))
	if not free.is_empty():
		pick(str(free.pick_random()))


# ---------------------------------------------------------------- the opponent

## Whether the opponent can be chosen here; campaigns and some modes bring their own.
func foe_open() -> bool:
	return _mode in ["play", "training"]


func _choose_villain(id: String) -> void:
	if _launching or _gallery or not _db.villains.has(id):
		return
	var actor: Dictionary = _db.villains[id]
	if actor.get("campaign_only", false) and not actor.has("members"):
		return
	_sound("plan_slam", -8.0)
	_villain = id
	_refresh()


func _choose_random_foe() -> void:
	var ids := list_of("villain")
	if ids.size() > 1:
		ids.erase(_villain)
	if not ids.is_empty():
		_choose_villain(str(ids.pick_random()))


# ---------------------------------------------------------------- the rules

func challenges() -> Dictionary:
	return _db.scenario.get("challenges", {})


## Difficulty and additional rules of the next match.
func set_challenges(settings: Dictionary) -> void:
	_db.scenario["challenges"] = settings.duplicate(true)
	if SoloMode.chosen(_db.scenario) and _count != SoloMode.HEROES:
		_set_count(SoloMode.HEROES)
	_refresh()


func places_ready() -> bool:
	return LocationPool.enabled_ids(_db, _excluded_locations).size() >= LocationPool.required_count(_db)


func can_launch() -> bool:
	return team_ready() and places_ready() and not _launching


func _sound(key := "click", volume := 0.0) -> void:
	if _session != null:
		_session.sound(key, volume)


## Shows the choices; hero_selection.gd adds the screen.
func _refresh() -> void:
	_part_sides()
	roster_changed.emit()
