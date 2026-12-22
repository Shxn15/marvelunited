extends RefCounted
## One cue per controller step. All tweens finish at the same state on skip.

static func play(p: PlaybackActions, e: Dictionary) -> void:
	var g := p.game
	var board := p.board
	var dash := board._core
	var m: SixEncounter.Member = g.six.members[e.id]
	var pawn: Puck = board.six_pucks[m.id]
	# While the game goes on (ActionLanes), no title card and nothing to read afterwards.
	var along: bool = e.get("along", false)
	if not along:
		p.skipping = false
	match e.kind:
		"six_move":
			p.plan.six_focus("move",e.number+"  "+m.name,e.message,e.row)
			await p._delay(0.56)
			for step in e.steps:
				if p.skipping:
					break
				var next: int = (int(e.from) + step + 1) % g.locations.size()
				dash.place(board,true,m.id,next)
				await p._pulse(next,0.48 if next != m.location else 0.75)
			dash.place(board,false)
		"six_bam":
			var title: String = m.name + " · BAM!"
			if p.plan and p.plan.visible:
				p.plan.six_focus("bam",title,e.message,0)
			else:
				p._show(title,p.BAM,e.message,true,"BAM!")
			for index in e.targets:
				p._highlight_location(index,m.color)
			board.focus_event(e.location)
			if WipSettings.enabled(WipSettings.BAM_BLOW):
				await p._blow(e,pawn,m.color,"",title,e.message)
			else:
				await p._delay(0.3)
				if not p.skipping:
					ComicImpact.play(p.hud._root,board.camera,pawn.global_position+Vector3.UP*0.84,ComicImpact.Kind.BAM,1.65,m.color)
				await p._delay(p._reading_time(e.message))
			for index in e.targets:
				board.location_views[index].set_highlight(false)
		"weak_spot":
			if not along:
				p._show(m.name,ActionArt.ICONS[e.symbol],e.message,true,"SCHWACHSTELLE")
			var stamp: MeshInstance3D = dash.slots[m.id][e.slot]
			var home := stamp.position
			stamp.show()
			p._note(e,"landed")
			stamp.position += Vector3.UP*3.1
			var drop := p.create_tween()
			drop.tween_property(stamp,"position",home,0.37).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await p._play(drop, e)
			if not p.skipping:
				ComicImpact.play(p.hud._root,board.camera,stamp.global_position,ComicImpact.Kind.RIPPLE,0.90,Sym.color(e.symbol))
			await p._delay(0.0 if along else 0.34)
			if e.cleared:
				var finish := MissionEffects.attach(p.hud._root,board.camera)
				await p._play(finish.complete(dash.cards[m.id],Vector3(2.99,0.055,2.12)), e)
				finish.queue_free()
				dash.cards[m.id].hide()
				p._note(e,"gone")
				await p._delay(0.0 if along else 0.65)
		"six_defeat":
			if p.finale_done:
				# The winning hit has already hurled the last one off the table.
				return
			if not along:
				p._show(m.name,TableStyle.hud_portrait(m.id),e.message,true,"BESIEGT")
			var end: Vector3 = board.to_local(dash.target(m.id))
			var flight := p.create_tween()
			flight.tween_property(pawn,"position",pawn.position.lerp(end,0.52)+Vector3.UP*2.35,0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			flight.parallel().tween_property(pawn,"scale",Vector3.ONE*0.53,0.34)
			flight.tween_property(pawn,"position",end,0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await p._play(flight, e)
			if not p.skipping:
				ComicImpact.play(p.hud._root,board.camera,pawn.global_position,ComicImpact.Kind.LAND,1.04,Color("#74ef91"))
			await p._delay(0.0 if along else 0.66)
