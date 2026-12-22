extends RefCounted
## High-resolution inspection. Keep every rule and life slot on the original
## print unobstructed. Show only the revealed target and the backs in solo.
const Print := preload("res://scripts/view/sentinels/print.gd")
const Kit := preload("res://scripts/view/stats/stats_kit.gd")


static func open(page: Control, game: GameController) -> void:
	var v := game.villain
	var board := Print.flat_dashboard(load(v.dashboard))
	page.add_child(board)
	board.position = Vector2(800,420)
	if game.hunting():
		_targets(page,game)
	else:
		Kit.portrait(page,v.id,Rect2(82,229,222,289))
		Kit.label(page,v.name.to_upper(),Rect2(20,532,346,45),35,Kit.GOLD,Kit.Draft.title,true)
		Kit.label(page,"%d / %d LEBEN" % [v.health,v.max_health],Rect2(20,579,346,34),24,Kit.WHITE,Kit.Draft.title,true)
	var plot: Dictionary = game.db.villains[v.id].plot
	var color := Color("#ff7269") if v.plot_value >= plot.red else Kit.GOLD if v.plot_value >= plot.yellow else Kit.WHITE
	Kit.heading(page,"AKTIVIERUNG",Vector2(1260,142),280,Kit.GOLD)
	Kit.label(page,"%d / %d" % [v.plot_value,v.plot_max],Rect2(1260,177,278,76),64,color,Kit.Draft.title)
	Kit.body(page,"Bei %d verliert ihr. Jeder Überlauf erhöht die Aktivierung um 1 pro Ort. Jede beseitigte Bedrohung senkt sie um 1." % v.plot_max,Rect2(1261,266,280,177),18,Kit.WHITE)
	Kit.heading(page,"K.O.",Vector2(1260,452),280,Kit.GOLD)
	Kit.body(page,v.ko_text,Rect2(1261,494,280,143),18,Kit.WHITE)
	Kit.heading(page,"NIMROD",Vector2(1260,644),280,Kit.GOLD)
	var hint := "Nach dem letzten Sentinel spielt Nimrod am Zugende sofort einen Masterplan." if game.hunting() else "Er spielt alle zwei Heldenkarten einen Masterplan. Sein BAM! verursacht jetzt %d Schaden." % v.behaviour.bam_damage(v.plot_value)
	Kit.body(page,hint,Rect2(1261,686,280,142),18,Kit.WHITE)


static func _targets(page: Control, game: GameController) -> void:
	var p := game.sentinels
	Kit.label(page,"ZIELMARKER",Rect2(20,33,346,50),30,Kit.GOLD,Kit.Draft.title,true)
	if game.solo_mode():
		_marker(page,0,292,"%d im Stapel" % p.pile.size(),true)
		if p.revealed:
			_marker(page,p.units.find(p.revealed),563,p.revealed.name,false)
		return
	var active := p.living()
	for i in active.size():
		var unit: VillainCompanion = active[i]
		var hero: HeroState = game.heroes[p.targets.find_key(unit)]
		var y := 427 + (i - (active.size()-1)*0.5)*239
		_marker(page,p.units.find(unit),y,hero.name,false)


static func _marker(page: Control, number: int, y: float, caption: String, back: bool) -> void:
	var token := Print.flat_token(number,back)
	page.add_child(token)
	token.position = Vector2(193,y)
	var size := TableStyle.fit(caption.to_upper(),Kit.Draft.title,24,306)
	Kit.label(page,caption.to_upper(),Rect2(20,y+79,346,37),size,Kit.WHITE,Kit.Draft.title,true)
