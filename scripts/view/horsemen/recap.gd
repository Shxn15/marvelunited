extends RefCounted
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Parts := preload("res://scripts/view/end/end_parts.gd")


static func present(parent: Control, g: GameController) -> void:
	Parts.slam(parent, "DAS VORSPIEL ENDET",Rect2(100,34,1400,144),98,Kit.GOLD,0.07,parent)
	Kit.label(parent,"APOCALYPSE ERWACHT   /   %d VON 4 REITERN GESCHWÄCHT" % g.prelude.defeated.size(),Rect2(80,169,1440,62),31,Kit.WHITE,Kit.Draft.title,true)
	for i in 4:
		var r: Dictionary = g.prelude.stages[i]
		var success: bool = r.id in g.prelude.defeated
		var frame := Kit.box(parent,Rect2(122 + i * 344,255,324,432))
		var art := HudSkin.picture(frame,load(r.back),Rect2(14,14,296,256))
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents = true
		Kit.label(frame,r.name.to_upper(),Rect2(12,285,300,42),33,Kit.WHITE,Kit.Draft.title,true)
		var status := "GESCHWÄCHT" if success else "ENTFESSELT"
		Kit.label(frame,status,Rect2(12,332,300,36),23,Color("#7affee") if success else Color("#ff888b"),Kit.Draft.title,true)
		Kit.label(frame,"+1 × " + Sym.label(r.reward) if success else "+1 Masterplan",Rect2(10,376,304,29),20,Kit.PALE,null,true)
		Kit.appear(frame,0.18 + i * 0.1,28)
	Kit.label(parent,"Eure Helden behalten ihre eigenen Aktionsmarker. Verteilt die Boni vor der Starthand.",Rect2(70,710,1460,52),23,Kit.WHITE,null,true)
