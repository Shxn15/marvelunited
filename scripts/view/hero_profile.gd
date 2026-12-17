extends "res://scripts/view/draft_profile.gd"
## The center column is a view of one hero. It never mutates the selected team.
var current: Breakdown


func build() -> void:
	_build_profile(false)


func present(hero: Breakdown, preview: Texture2D, order: int, next: int, starred: bool) -> void:
	visible = hero != null
	if not hero:
		current = null
		return
	if current != hero:
		current = hero
		_populate()
	piece.present(hero.hero_id, hero.tint, preview, "ZUG  %d" % order if order > 0 else "")
	var primary := order == 0 and next > 0
	if primary != bool(action.get_meta("gold",true)):
		Draft.style(action,19,"gold" if primary else "")
		action.set_meta("gold",primary)
	action.disabled = not primary and order == 0
	action.text = "TEAM VOLL" if action.disabled else ("+  INS TEAM   ·   ZUG %d" % next if primary else "IM TEAM   ·   ZUG %d" % order)
	action.tooltip_text = "Entferne zuerst einen Helden." if action.disabled else ("Hinzufügen" if primary else "Aus dem Team entfernen")
	_star(starred)


func _populate() -> void:
	var hero := current
	_heading(hero.origin,hero.title)
	_role.text = Breakdown.ROLES[hero.role]
	_role.add_theme_stylebox_override("normal", Draft.panel(Draft.INK.lerp(hero.tint,0.40),hero.tint.lightened(0.18),6))
	_deck.text = "%d KARTEN" % hero.cards
	_features.text = "%d SPEZIAL" % hero.special_count
	_description.text = Breakdown.HINTS[hero.role]
	var tags := PackedStringArray([hero.strength()])
	if hero.total() >= 19:
		tags.append("Viele Symbole")
	if hero.exclusive:
		tags.append("Kickstarter-exklusiv")
	Draft.fit(_byline, "   /   ".join(tags), 15)
	_total.text = "%d GESAMT" % hero.total()
	for i in _rows.size():
		_rows[i].update_count(hero)
	_special_label.text = "SPEZIALKARTEN"
	if hero.specials.size() > 3:
		_special_label.text += "    /    3 VON %d    ·    ALLE UNTER KARTEN" % hero.specials.size()
	_special_label.visible = not hero.specials.is_empty()
	var columns := clampi(hero.specials.size(),1,3)
	var width := floori(718.0/columns)-10
	for i in _specials.size():
		var panel := _specials[i]
		panel.visible = i < hero.specials.size()
		if panel.visible:
			panel.position = Vector2(i*(width+10),592)
			panel.display(hero.specials[i], width)
	_animate()
