class_name FilterPanel
extends Control
## Over the board of the selection: the order, every team and every set as a small key, and the way to
## heroes the player never wants to see.

signal changed
signal hiding_wanted

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const WIDE := 700.0
var _filter: RosterFilter
var _teams: Array = []
var _packs: Array = []
var _hero := true
var _keys: Array[Control] = []


func _init() -> void:
	name = "FilterPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func open(filter: RosterFilter, actors: Array, hero: bool) -> void:
	_filter = filter
	_hero = hero
	_teams = RosterCatalog.largest(actors) if hero else []
	_packs = RosterCatalog.largest(actors, true)
	_build()
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_keys.clear()
	size.x = WIDE
	var y := 18.0
	y = _row("REIHENFOLGE", RosterFilter.ORDERS, _filter.order, y, func(i: int) -> void: _filter.order = i)
	if not _teams.is_empty():
		y = _row("TEAM", _teams.map(RosterCatalog.short), _teams.find(_filter.team), y, func(i: int) -> void: _filter.team = "" if _filter.team == _teams[i] else _teams[i])
	y = _row("SET", _packs.map(func(pack: String) -> String: return pack.to_upper()), _packs.find(_filter.pack), y, func(i: int) -> void: _filter.pack = "" if _filter.pack == _packs[i] else _packs[i])
	y += 6.0
	var reset := LobbyKit.key(self, "ZURÜCKSETZEN", Rect2(WIDE - 172, y, 150, 38), 16)
	reset.name = "Reset"
	reset.pressed.connect(func() -> void:
		_filter.clear()
		_build()
		changed.emit())
	if _hero:
		var hide_some := LobbyKit.key(self, "HELDEN AUSBLENDEN", Rect2(22, y, 200, 38), 16)
		hide_some.name = "HideHeroes"
		hide_some.tooltip_text = "Helden, die du nie sehen willst, auch nicht beim Zufall"
		hide_some.pressed.connect(func() -> void: hiding_wanted.emit())
	size.y = y + 56.0
	var glass := LobbyKit.pane(self, Rect2(Vector2.ZERO, size), LobbyKit.SKY, {"corner": 16.0, "reach": 60.0, "solid": 0.97})
	move_child(glass, 0)


func _row(title: String, words: Array, now: int, y: float, choose: Callable) -> float:
	Kit.lettering(self, title, Vector2(24, y), 16, LobbyKit.GOLD, 2)
	y += 26.0
	var x := 22.0
	var font := Kit.Art._type(0)
	for i in words.size():
		var wide := ceilf(font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 24.0
		if x + wide > WIDE - 20.0:
			x = 22.0
			y += 36.0
		var key := LobbyKit.key(self, words[i], Rect2(x, y, wide, 30), 14, null, LobbyKit.GOLD if i == now else Color.TRANSPARENT)
		key.pressed.connect(func() -> void:
			choose.call(i)
			_build.call_deferred()
			changed.emit())
		_keys.append(key)
		x += wide + 7.0
	return y + 46.0
