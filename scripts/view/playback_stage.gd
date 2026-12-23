class_name PlaybackStage
extends Node
## State of the villain-turn playback and its building blocks: tweens, title
## cards, reading time, highlights, figure hops and falls, and text helpers.

const BAM := preload("res://assets/textures/tokens/bam.svg")
const LIFE := preload("res://assets/textures/tokens/life.svg")
const CRISIS := preload("res://assets/textures/tokens/crisis.svg")
const ACCENT := Color("#ff694c")
const PlaybackText := preload("res://scripts/view/playback_text.gd")
static var studio_profile := preload("res://design/studio.tres")

var board: BoardView
var hud: Hud
var game: GameController
var events: Array[Dictionary] = []
var running := false
var villain_turn := false
var plan: MasterPlanView
var skipping := false
var _panel: PanelContainer
var _heading: Label
var _icon: TextureRect
var _caption: Label
var _stage: Label
var _slide: Tween
var _visible_crises := 0
## The BAM! text that stays while the game goes on, and the title and text shown below it.
var held := HeldText.new()
var _below: Array[Label] = []
var _shown: Array = []
## Largest height of the panel: the villain's deck stands below it.
const ROOM := 660.0

## Emitted every frame while this node is in the scene. Playback waits on it, not on
## SceneTree.process_frame: when the table is left (restart, menu) the node stops
## processing and a running animation simply ends instead of resuming outside the tree.
signal frame_passed


func _process(delta: float) -> void:
	held.advance(delta)
	frame_passed.emit()


## A cue that runs along with the game (ActionLanes) has its own tempo.
func _delay(seconds: float, cue := {}) -> void:
	var remaining := seconds
	while remaining > 0.0 and not skipping:
		await frame_passed
		remaining -= get_process_delta_time() * float(cue.get("tempo", 1.0))


func _play(tween: Tween, cue := {}) -> void:
	# Seek the current animation to its exact end, including landing callbacks.
	# Killing it on Space would leave hidden markers or a half-turned card.
	tween.pause()
	while tween.is_valid():
		if not skipping:
			await frame_passed
		if not tween.custom_step(60.0 if skipping else get_process_delta_time() * float(cue.get("tempo", 1.0))):
			break
	tween.kill()


func _hero_present(index: int) -> bool:
	return game.heroes_at(index).any(func(h): return not h.ko)


func _threat_text(e: Dictionary) -> String:
	return PlaybackText.threat_text(game, e)


func _figures_moving() -> bool:
	for puck in board.hero_pucks + [board.villain_puck] + board.six_pucks.values():
		if puck.is_moving():
			return true
	return false


func _reading_time(message: String) -> float:
	return PlaybackText.reading_time(message)


func _set_crisis(e: Dictionary, placed: bool) -> void:
	var count: int = e.total if placed else e.total-e.amount
	if e.target is HeroState:
		var tag := board._crisis[e.target.index]
		tag.visible = count > 0
		tag.get_child(0).text = str(count) if count > 1 else ""
	else:
		var tile: LocationView = board.location_views[e.location]
		tile.set_crisis_count(count)
		if game.villain.protected_by_location_crises:
			_visible_crises += int(e.amount) if placed else -int(e.amount)
			hud._plot.text = "KRISEN  ×%d" % _visible_crises


func _set_plot(value: int) -> void:
	var v := game.villain
	board._core.set_plot(value)
	hud._plot.text = "%s  %d/%d" % ["AKT." if game.sentinels and not game.sentinels.challenge else v.plot_name.to_upper(),value,v.plot_max]


func _pulse(index: int, duration: float, color := ACCENT) -> void:
	board.focus_event(index)
	_highlight_location(index,color)
	await _delay(duration)
	board.location_views[index].set_highlight(false)


func _wave_text(wave: Array) -> String:
	return PlaybackText.wave_text(game, wave)


func _highlight_location(index: int, color: Color) -> void:
	var tile: LocationView = board.location_views[index]
	tile.set_highlight(true)
	tile._outline.material_override.set_shader_parameter("tint",color)


## The player has put a figure down on its new place.
func show_landing(pawn: Puck) -> void:
	ComicImpact.play(hud._root, board.camera, pawn.global_position, ComicImpact.Kind.RIPPLE, 1.12, pawn.color.lightened(0.25))


func _full(index: int) -> void:
	if not skipping and not WipSettings.enabled(WipSettings.OVERFLOW):
		ComicImpact.play(hud._root,board.camera,board.location_position(index)+Vector3(0,0.65,-1.7),
			ComicImpact.Kind.FULL,1.0,TableStyle.GOLD)


func _hop(t: float, flyer: Node3D, start: Vector3, end: Vector3) -> void:
	flyer.position = start.lerp(end,t)+Vector3.UP*(sin(PI*t)*2.1)
	flyer.rotation.z = sin(PI*t)*0.27


func _fall(t: float, slot: MeshInstance3D, home: float) -> void:
	slot.show()
	var turn := minf(1.0,t/0.72)
	var bounce := maxf(0,(t-0.72)/0.28)
	slot.position.y = home + 8.5*(1.0-turn*turn) + 0.19*sin(PI*bounce)
	slot.rotation.z = (1.0-turn)*0.54
	slot.scale = Vector3.ONE*(1.0+(1.0-turn)*0.48+0.12*sin(PI*bounce))


func _show(title: String, texture: Texture2D, caption: String, slide := false, stage := "MISSION") -> void:
	if plan and plan.visible:
		plan.describe(title,caption)
		return
	if not _panel:
		_panel = PanelContainer.new()
		_panel.add_theme_stylebox_override("panel",TableStyle.skin("navy",18))
		hud._root.add_child(_panel)
		_panel.position = Vector2(18,Hud.TOP_H+24)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",9)
		_panel.add_child(column)
		column.minimum_size_changed.connect(_fit.call_deferred)
		_stage = TableStyle.title("",16,TableStyle.MUTED)
		_stage.add_theme_font_override("font",TableStyle.name_font)
		_heading = TableStyle.title("",23,TableStyle.GOLD)
		_icon = TableStyle.icon(null,236)
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_caption = TableStyle.title("",17)
		_caption.add_theme_font_override("font", TableStyle.body_font)
		_below = [TableStyle.title("",19,TableStyle.GOLD), TableStyle.title("",17)]
		_below[1].add_theme_font_override("font", TableStyle.body_font)
		for node in [_stage,_heading,_icon,_caption] + _below:
			column.add_child(node)
			if node is Label:
				node.custom_minimum_size.x = 236
				node.size.x = 236
				node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shown = [title, texture, caption, false, stage]
	var stands := held.stands(caption)
	_below[0].text = title.to_upper()
	_below[1].text = caption
	for label in _below:
		label.visible = stands and not label.text.is_empty()
	if stands:
		title = held.title
		caption = held.text
		texture = BAM
		slide = false
	else:
		_stage.text = stage.to_upper()
	_heading.text = title.to_upper()
	_caption.text = caption
	_caption.visible = not caption.is_empty()
	_icon.texture = texture
	_icon.visible = texture != null
	if texture:
		var ratio := float(texture.get_height()) / texture.get_width()
		_icon.custom_minimum_size.y = 90.0 if is_equal_approx(ratio,1.0) else minf(328,ratio*236)
	_panel.reset_size()
	_panel.show()
	if _slide and _slide.is_valid():
		_slide.kill()
	_panel.position.x = 18
	if slide:
		_panel.position.x = -105
		_slide = create_tween()
		_slide.tween_property(_panel,"position:x",18,0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Two long texts do not fit below each other: then the new one takes the place.
func _fit() -> void:
	_panel.reset_size()
	if _below[1].visible and _panel.size.y > ROOM:
		held.drop()
		_show.callv(_shown)


## WIP overflow explanation: the occupied slots of the full location glow red and a
## callout says "KEIN PLATZ MEHR – ÜBERLAUF" with the consequence. Returns the glows
## it changed with their former state, for _unmark_overflow().
func _mark_overflow(index: int, consequence: String, seconds: float) -> Array:
	if skipping or not WipSettings.enabled(WipSettings.OVERFLOW):
		return []
	var tile: LocationView = board.location_views[index]
	var changed := []
	for i in mini(game.locations[index].tokens.size(), tile._glows.size()):
		var glow: MeshInstance3D = tile._glows[i]
		changed.append([glow, glow.visible, glow.material_override.get_shader_parameter("tint")])
		glow.material_override.set_shader_parameter("tint", OverflowCallout.RED)
		glow.show()
	var row: Node3D = tile._tokens[tile._tokens.size() / 2] if not tile._tokens.is_empty() else tile
	OverflowCallout.play(hud._root, board.camera, row.global_position + Vector3.UP * 0.6, consequence, seconds)
	return changed


func _unmark_overflow(changed: Array) -> void:
	for entry in changed:
		var glow: MeshInstance3D = entry[0]
		if is_instance_valid(glow):
			glow.visible = entry[1]
			glow.material_override.set_shader_parameter("tint", entry[2])


## A blow at a place on the table: in light (WIP "Treffer aus Licht", `power`) or as before in
## ink and smoke (`reach`, `color`). `figure` is who is hit, `text` the damage beside it.
func _impact(at: Vector3, power: float, reach: float, color: Color, text := "", figure: Puck = null, tint := HoloHit.BLUE) -> void:
	if HoloMoves.on():
		var foot := figure.global_position.y + 0.04 if figure != null else at.y + 0.02
		HoloMoves.blow(self, at, foot, power, text, figure, tint)
		return
	var hit := ComicImpact.play(hud._root, board.camera, at, ComicImpact.Kind.STRIKE, reach, color)
	hit.show_damage = not text.is_empty()
	hit.damage_text = text


## WIP discard mode: a short strike on the hit hero's figure.
func _hero_hit(hero: HeroState, amount: int) -> void:
	if hero.index >= board.hero_pucks.size():
		return
	var puck: Puck = board.hero_pucks[hero.index]
	_impact(puck.global_position+Vector3.UP*0.74, 1.0, 1.1, hero.color, "−%d" % amount, puck, HoloHit.RED)


## WIP discard mode: name the K.O. when the damage takes the last hand card. While
## the damage cue plays, the hand still holds the cards before the discards.
func _knock_out_hint(actor: Variant, amount: int) -> String:
	if not actor is HeroState or not WipSettings.enabled(WipSettings.DISCARD):
		return ""
	var hero: HeroState = actor
	if hero.ko or amount < hero.hand.size():
		return ""
	return "\nK.O.! " + game.villain.ko_text


## WIP: a large celebration of a completed mission, with its reward in plain words.
func _celebrate(e: Dictionary) -> void:
	var mission := {}
	for m in game.missions:
		if m.counter == e.token:
			mission = m
	var party := MissionCelebration.new()
	party.name = "MissionCelebration"
	party.passive = e.get("along", false)
	hud._root.add_child(party)
	party.celebrate(mission, MissionRules.reward_text(game, e.get("number", game.missions_completed)),
		HudDisplay.MISSION_COLORS.get(e.token, TableStyle.GOLD), MissionDashboard.TOKENS.get(e.token))
	while is_instance_valid(party) and not party.finished() and not skipping:
		await frame_passed
	if is_instance_valid(party):
		party.queue_free()


func _punch() -> void:
	if skipping:
		return
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.punch()
