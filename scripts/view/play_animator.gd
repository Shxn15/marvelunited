class_name PlayAnimator
extends RefCounted

static var studio_profile := preload("res://design/studio.tres")
## WIP "Ausspielanimation" (WipSettings.PLAY_ANIMATION): the played card lifts off and
## flies into the storyline, then the symbols of the new and of the previous hero card
## fly to the action buttons and a special glows briefly. A face-down card flies with
## its back. Visual only and never blocking: the flights live on the HUD's FlightLayer
## and go on next to the following clicks. Plays only when a new hero card entered the
## storyline; "Schnell" shortens every flight. With WIP "Ausspielen mit Schwung"
## (STORY_PLAY) the card draws back, turns over in an arc (PlayedCard) and lands with a thud.

## A card has hit the storyline (STORY_PLAY); the table shakes a little.
signal struck

const TIMING := {
	WipSettings.PLAY_FULL: {"card": 0.45, "symbol": 0.40, "stagger": 0.07},
	WipSettings.PLAY_FAST: {"card": 0.30, "symbol": 0.24, "stagger": 0.035},
}
const FLASH := Color(1.9, 1.7, 1.15)

var hud: HudDisplay
## Last storyline length seen by after_refresh(); -1 before the first refresh.
var _seen := -1
## The hand card captured right before it was played: {"card","rect","rotation","front"} and
## for PlayedCard {"centre","zoom","unfolded","height","lean","rim","shine"}.
var _launch: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(p_hud: HudDisplay) -> void:
	hud = p_hud
	_rng.randomize()


## Right before the hand card at `index` is played: remember where it was.
func note_card(index: int) -> void:
	_launch = {}
	if index < 0 or index >= hud.hand_view._cards.size():
		return
	var view := hud.card_shown(index)
	var shown := view.size * view.scale
	var height := view.height_at(view._expanded)
	_launch = {"card": view.card, "rotation": view.rotation, "front": view._front,
		"rect": Rect2(view.get_global_transform() * (view.size * 0.5) - shown * 0.5, shown),
		"centre": view.get_global_transform() * (Vector2(view.size.x, height) * 0.5),
		"zoom": view.scale.x, "unfolded": view._expanded, "height": height}
	for part: String in ["lean", "rim", "shine"]:
		_launch[part] = view.paper.get(part) if view.paper != null else Vector2.ZERO if part == "lean" else 0.0


## After every HUD refresh: animate a hero card that entered the storyline since.
func after_refresh() -> void:
	var game := hud.game
	var count := game.storyline.size()
	var grew := _seen >= 0 and count == _seen + 1
	_seen = count
	var launch := _launch
	_launch = {}
	if not grew or not WipSettings.enabled(WipSettings.PLAY_ANIMATION):
		return
	var entry: Dictionary = game.storyline.back()
	if entry.get("type") != "hero" or not is_same(game.turn.get("entry"), entry):
		if WipSettings.enabled(WipSettings.STORY_PLAY):
			hud.story_bar.make_room()
		return
	play(entry, launch)


func play(entry: Dictionary, launch: Dictionary) -> void:
	var timing: Dictionary = TIMING.get(WipSettings.play_mode(), TIMING[WipSettings.PLAY_FULL])
	var bar := hud.story_bar
	var number := hud.game.storyline.size()
	var target := bar.strip_numbered(number)
	if target == null:
		return
	var card: HeroCard = entry.card
	var facedown := bool(entry.get("facedown", false))
	if launch.get("card") != card or not launch.has("rect"):
		launch = _from_the_fan(card)
		if entry.has("helper") and hud.commander_view != null:
			launch.rect = hud.commander_view.place_of(card)
			launch.centre = launch.rect.get_center()
			launch.zoom = launch.rect.size.x / CardView.CARD_SIZE.x
	var swing := WipSettings.enabled(WipSettings.STORY_PLAY)
	var flight := PlayedCard.flight(entry, hud.game.villain, launch, target) if swing else _glide(entry, launch, target)
	flight.duration = timing.card * studio_profile.flugzeit_faktor
	if swing:
		flight.duration *= studio_profile.ausspielen_dauer / TIMING[WipSettings.PLAY_FULL].card
	flight.landed = _strike.bind(number) if swing else bar.land.bind(number)
	if swing:
		_sound("card_swish", studio_profile.ausspielen_wusch, _rng.randf_range(0.95, 1.08))
	else:
		_sound("whoosh", -9.0)
	bar.hold(number)
	hud.flights.add(flight)
	# The symbols leave the card as soon as it lies there.
	var start: float = flight.duration * (1.0 if swing else 0.8)
	var lane := 0
	for source in _symbol_sources(entry, number):
		for i in source.symbols.size():
			var sym: String = source.symbols[i]
			if _fly_symbol(source.strip, i, source.symbols.size(), sym, start + lane * timing.stagger, timing.symbol):
				lane += 1
	if not facedown and card.has_special():
		_glow_special(start + lane * timing.stagger)
	if swing:
		bar.make_room()


## Played without a click on the hand (e.g. a random card): it starts in the fan.
func _from_the_fan(card: HeroCard) -> Dictionary:
	var fan := hud.hand_view.get_global_rect()
	var from := Rect2(Vector2(fan.get_center().x - CardView.CARD_SIZE.x * 0.5, fan.end.y - HandView.VISIBLE_HEIGHT), CardView.CARD_SIZE)
	return {"card": card, "rect": from, "rotation": 0.0, "front": ActionArt.front(card), "centre": from.get_center(),
		"zoom": 1.0, "unfolded": 1.0, "height": CardView.CARD_SIZE.y, "lean": Vector2.ZERO, "rim": 0.0, "shine": 0.0}


func _sound(key: String, volume: float, pitch := 1.0) -> void:
	var session := ReleaseSessionService.lookup(hud)
	if session != null:
		session.sound(key, volume, pitch)


## The card has landed: a thud, its neighbours jump, the table shakes a little.
func _strike(number: int) -> void:
	hud.story_bar.land(number)
	hud.story_bar.jolt(number)
	_sound("card_set", studio_profile.ausspielen_lautstaerke, _rng.randf_range(0.95, 1.05))
	struck.emit()


## The straight flight without STORY_PLAY; the card changes when it arrives.
func _glide(entry: Dictionary, launch: Dictionary, target: StoryStrip) -> FlightLayer.Flight:
	var card: HeroCard = entry.card
	var hero: HeroState = entry.get("helper", entry.hero)
	var facedown := bool(entry.get("facedown", false))
	var slot := target.get_global_rect()
	var landing := Vector2(slot.size.y * CardView.CARD_SIZE.aspect(), slot.size.y)
	var flight := FlightLayer.Flight.new()
	flight.from = launch.rect
	flight.from_rotation = launch.rotation
	flight.to = Rect2(slot.get_center() - landing * 0.5, landing)
	flight.to_rotation = _rng.randf_range(-0.07, 0.07)
	flight.arc = _rng.randf_range(-studio_profile.flugbogen, studio_profile.flugbogen)
	var front: Texture2D = launch.front
	if front != null and WipSettings.enabled(WipSettings.CARD_FEEL):
		flight.paper = CardPaper.of(card, hero.color)
		flight.paper.turn = PI if facedown else 0.0
	elif facedown or front == null:
		var cover := TableStyle.hud_portrait(hero.id)
		flight.painter = func(canvas: CanvasItem, box: Rect2, _alpha: float) -> void:
			DeckTray.draw_back(canvas, box, cover, hero.color, hero.name)
	else:
		flight.texture = front
	return flight


## The strips whose symbols feed this turn: the new card and, when shared, the previous one.
func _symbol_sources(entry: Dictionary, number: int) -> Array:
	var game := hud.game
	var sources := []
	var own := GameController.story_symbols(entry)
	if not own.is_empty():
		sources.append({"strip": hud.story_bar.strip_numbered(number), "symbols": own})
	var previous := game.previous_hero_entry(number - 1)
	if game.turn.get("no_sharing", false) or previous.is_empty() or previous.get("facedown", false):
		return sources
	var shared := GameController.story_symbols(previous)
	var index := -1
	for i in game.storyline.size():
		if is_same(game.storyline[i], previous):
			index = i
	var strip := hud.story_bar.strip_numbered(index + 1)
	if not shared.is_empty() and strip != null:
		sources.append({"strip": strip, "symbols": shared})
	return sources


func _fly_symbol(strip: StoryStrip, i: int, count: int, sym: String, delay: float, duration: float) -> bool:
	var icon: TextureRect = hud.dock._icons.get(sym)
	if strip == null or not is_instance_valid(icon):
		return false
	var drawn := strip.drawn_symbols()
	var box := StoryStrip.symbol_box(i, maxi(count, drawn.size()))
	var xf := strip.get_global_transform()
	var flight := FlightLayer.Flight.new()
	flight.texture = ActionArt.ICONS.get(sym, ActionArt.ICONS.special)
	flight.from = Rect2(xf * box.position, box.size * xf.get_scale())
	flight.to = icon.get_global_rect()
	flight.delay = delay + _rng.randf_range(0.0, 0.03)
	flight.duration = duration
	flight.arc = _rng.randf_range(24.0, 60.0) * (1.0 if i % 2 == 0 else -1.0)
	flight.glow = Color(Sym.color(sym), 0.7)
	flight.landed = _flash.bind(sym)
	hud.flights.add(flight)
	return true


## A short golden halo on the special button.
func _glow_special(delay: float) -> void:
	var icon: TextureRect = hud.dock._icons.get("special")
	if not is_instance_valid(icon):
		return
	var flight := FlightLayer.Flight.new()
	flight.texture = HudSkin.art("special_sticker")
	var box := icon.get_global_rect()
	flight.from = box.grow(6.0)
	flight.to = box.grow(14.0)
	flight.delay = delay
	flight.duration = 0.55
	flight.end_alpha = 0.0
	flight.glow = Color(TableStyle.GOLD, 0.95)
	flight.landed = _flash.bind("special")
	hud.flights.add(flight)


## Light up the arrived symbol's button icon for a moment.
func _flash(sym: String) -> void:
	var icon: TextureRect = hud.dock._icons.get(sym)
	if not is_instance_valid(icon):
		return
	var base := Color(1, 1, 1, icon.modulate.a)
	icon.modulate = Color(FLASH, base.a)
	icon.create_tween().tween_property(icon, "modulate", base, 0.28).set_trans(Tween.TRANS_SINE)
