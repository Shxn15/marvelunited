extends SceneTree
## Concept art of the main menu, drawn with the parts of the game. Not part of the game.
## godot --path . --script res://design/hauptmenue/szene/konzept.gd -- haupt|weiter|kampagne|online
const DIR := "res://design/hauptmenue/szene/"
const X := 56.0
const W := 456.0
var ui: Control
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	WipSettings.use_defaults()
	var args := OS.get_cmdline_user_args()
	var state: String = args[0] if not args.is_empty() else "haupt"
	var stage: TextureRect = load(DIR + "buehne.gd").new()
	ui = load(DIR + "ui.gd").new()
	match state:
		"weiter":
			stage.hero = "wolverine"
			stage.foe = "magneto"
			stage.foe_at = Vector2(0.822, 0.045)
			stage.foe_high = 1.02
			stage.foe_eyes = 0.10
		"kampagne":
			stage.foe = "thanos"
			stage.foe_at = Vector2(0.835, 0.055)
			stage.foe_high = 0.98
			stage.foe_eyes = 0.22
			stage.foe_gems = [[0.7037, 0.1862, 0.036, Color(1.0, 0.45, 0.05)], [0.7917, 0.1378, 0.043, Color(1.0, 0.05, 0.05)],
				[0.9370, 0.1130, 0.043, Color(0.05, 0.65, 0.95)], [0.9317, 0.2259, 0.062, Color(1.0, 0.62, 0.05)]]
		"online":
			stage.red = 0.0
			stage.hero_at = 0.465
			stage.hero_high = 0.68
			stage.hero_foot = 0.850
			var blue := Color("#2f9bff")
			stage.guests = [{"id": "captain_america", "at": 0.930, "high": 0.40, "foot": 0.660, "lamp": blue},
				{"id": "cyclops", "at": 0.797, "high": 0.43, "foot": 0.680, "lamp": blue}, {"id": "thor", "at": 0.655, "high": 0.46, "foot": 0.705, "lamp": blue}]
	root.add_child(stage)
	root.add_child(ui)
	ui.shade()
	ui.logo(Rect2(48, 26, 300, 182))
	ui.text("STORYLINE HEROES", Vector2(60, 212), 23, ui.GOLD, 2)
	if state == "weiter":
		ui.entry(Rect2(X, 270, W, 116), "WEITERSPIELEN", "GEGEN MAGNETO  ·  RUNDE 4", 56, true)
		ui.key("NEUE PARTIE", Rect2(X, 402, W, 46), 20)
		ui.entry(Rect2(X, 464, W, 84), "KAMPAGNE", "INFINITY GAUNTLET  ·  KAMPF 2 VON 4", 46)
		ui.entry(Rect2(X, 564, W, 84), "ONLINE", "MIT FREUNDEN, JEDER AN SEINEM PC", 46)
		_small(664)
		ui.daily("MAGNETO", "Er hat noch 5 Leben, dein Team spielt Runde 4.", "DEINE LETZTE PARTIE", "")
	else:
		ui.entry(Rect2(X, 270, W, 116), "SPIELEN", "TEAM UND GEGNER WÄHLEN", 68, state == "haupt")
		ui.entry(Rect2(X, 404, W, 92), "KAMPAGNE", "INFINITY GAUNTLET  ·  KAMPF 2 VON 4", 50, state == "kampagne")
		ui.entry(Rect2(X, 512, W, 92), "ONLINE", "MIT FREUNDEN, JEDER AN SEINEM PC", 50, state == "online")
		_small(624)
		match state:
			"haupt": ui.daily("GREEN GOBLIN", "Den hast du noch nie besiegt.")
			"kampagne": ui.daily("THANOS", "Er hat schon drei von sechs Steinen.", "INFINITY GAUNTLET", "WEITERKÄMPFEN")
			"online": ui.daily("MIT FREUNDEN", "Einer öffnet die Lobby, die anderen geben den Code ein.", "2 BIS 4 SPIELER", "", ui.SKY)
	ui.badge(8, "SPEZIALAGENT", 310, 750)
	ui.rail(["GALERIE", "STATISTIKEN", "REGELN", "TV-MODUS", "EINSTELLUNGEN"], "BEENDEN")
	await create_timer(1.2).timeout
	for i in 3: await process_frame
	var file := ProjectSettings.globalize_path("user://hauptmenue_%s.png" % state)
	root.get_texture().get_image().save_png(file)
	print("Bild: ", file)
	quit()


func _small(y: float) -> void:
	ui.key("TRAINING", Rect2(X, y, W * 0.5 - 6, 46), 20)
	ui.key("TUTORIAL", Rect2(X + W * 0.5 + 6, y, W * 0.5 - 6, 46), 20)
