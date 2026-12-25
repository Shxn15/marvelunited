class_name PlacePlate
extends Control
## The name plate at the foot of a place in the online lobby: who sits there, the hero, whether it
## is ready and how good the line is; and what one can do there.

## One's own hero, or that of a bot, is to be another one; a bot takes the place; the bot goes.
signal change_wanted
signal bot_wanted
signal bot_unwanted

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const LARGE := Vector2(292, 74)
const SMALL := Vector2(250, 58)

var _stamp := ""
var _bars: LobbyKit.Bars


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `place` as in the LobbyRoom, {} for a free one; `hero`: the name of its hero. `mine`: of this
## player; `host`: this player is the host. A small plate has no buttons.
func show_place(place: Dictionary, hero: String, mine: bool, host: bool, small: bool) -> void:
	var stamp := str([place.get("id"), place.get("name"), place.get("ready"), place.get("bot"), hero, mine, host, small])
	if stamp != _stamp:
		_stamp = stamp
		size = SMALL if small else LARGE
		for child in get_children():
			remove_child(child)
			child.queue_free()
		_bars = null
		if place.is_empty():
			_free(host, small)
		else:
			_taken(place, hero, mine, host, small)
	if _bars != null:
		_bars.line = place.line


func _free(host: bool, small: bool) -> void:
	LobbyKit.pane(self, Rect2(Vector2.ZERO, size), LobbyKit.DIM, {"reach": 16.0, "solid": 0.72})
	Kit.lettering(self, "FREIER PLATZ", Vector2(20, 7 if small else 10), 20, Kit.MUTED)
	Kit.lettering(self, "WARTET AUF FREUNDE", Vector2(21, 33 if small else 41), 13, Color("#6f8daa"), 1)
	if host and not small:
		var bot := LobbyKit.key(self, "BOT DAZU", Rect2(size.x - 112, size.y * 0.5 - 18, 96, 36))
		bot.name = "Bot"
		bot.tooltip_text = "Ein Bot spielt hier mit. Kommt noch ein Freund, macht er ihm Platz."
		bot.pressed.connect(func() -> void: bot_wanted.emit())


func _taken(place: Dictionary, hero: String, mine: bool, host: bool, small: bool) -> void:
	var light := LobbyKit.GOLD if mine else LobbyKit.GREEN if place.ready else LobbyKit.SKY
	LobbyKit.pane(self, Rect2(Vector2.ZERO, size), light, {"reach": 40.0, "solid": 0.90})
	var room := 158.0 if not mine else 128.0
	var name_color := LobbyKit.GOLD if mine else Kit.SOFT if place.bot else Kit.PAPER
	Kit.lettering(self, place.name.to_upper(), Vector2(20, 4 if small else 6), 23 if small else 27, name_color, 0, size.x - 110.0 if small else 80.0 if place.bot else room)
	var line := hero.to_upper() if place.ready else "DU WÄHLST GERADE" if mine else "WÄHLT EINEN HELDEN …"
	Kit.lettering(self, line, Vector2(21, 33 if small else 42), 15 if small else 17, Kit.PAPER if place.ready or mine else Kit.SOFT, 1,
		size.x - (110.0 if small and place.ready else 40.0) if not place.ready or small or place.bot else room)
	var keys: bool = not small and ((mine and place.ready) or (host and place.bot))
	if keys:
		var change := LobbyKit.key(self, "WECHSELN", Rect2(size.x - 162, 9, 92, 29) if place.bot else Rect2(size.x - 112, size.y * 0.5 - 18, 96, 36), 15 if place.bot else 16)
		change.name = "Change"
		change.pressed.connect(func() -> void: change_wanted.emit())
		if place.bot:
			var go := LobbyKit.key(self, "WEG", Rect2(size.x - 62, 9, 48, 29), 15)
			go.name = "Away"
			go.pressed.connect(func() -> void: bot_unwanted.emit())
	elif place.ready:
		add_child(LobbyKit.Tick.new(Vector2(size.x - 38, size.y * 0.5), 15.0 if small else 17.0))
	if not place.bot and not keys and place.id != LobbyRoom.HOST:
		_bars = LobbyKit.Bars.new(Vector2(size.x - (90 if place.ready else 46), size.y * 0.42), place.line)
		add_child(_bars)
