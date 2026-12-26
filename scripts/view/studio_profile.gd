@tool
extends Resource
## Shared presentation settings for the game and the F6 previews.
@export_group("Hauptmenü")
@export_range(0, 25, 1) var hover_versatz: float = 14.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var hover_dauer: float = 0.14
@export_range(0.1, 1.0, 0.01, "suffix:s") var einflug_dauer: float = 0.42
@export_range(0, 100, 1) var einflug_weg: float = 40.0
@export_group("Bühne der Menüs")
## From the look of one screen to that of the next.
@export_range(0.1, 2.0, 0.05, "suffix:s") var buehne_schwenk: float = 0.6
## A hero builds up out of points of light.
@export_range(0.1, 1.5, 0.02, "suffix:s") var buehne_held: float = 0.42
## The next opponent comes up in the sky.
@export_range(0.1, 1.5, 0.05, "suffix:s") var buehne_gegner: float = 0.45
@export_group("Kamera und Licht")
@export_range(18, 38, 1, "degrees") var sichtfeld: float = 25.0
@export var umgebungsfarbe := Color("#dce8ff")
@export_range(0, 2, 0.01) var umgebungslicht: float = 0.54
@export var hauptfarbe := Color("#fff3e4")
@export_range(0, 3, 0.01) var hauptlicht: float = 1.03
@export var gegenfarbe := Color("#a5eaff")
@export_range(0, 3, 0.01) var gegenlicht: float = 1.25
@export_group("Holo-Tisch")
## Light the lines, the rim and the eagle give off; 0 switches the bloom off.
@export_range(0, 2, 0.05) var tisch_leuchten: float = 1.0
## Haze over the city around the glass.
@export_range(0, 1, 0.05) var tisch_tiefe: float = 0.8
## Lamps mirrored in the glass; they move with the camera.
@export_range(0, 2, 0.05) var tisch_glanz: float = 1.0
## Soft shadows of cards and boards on the glass, from the next match on.
@export_range(0, 1, 0.05) var tisch_schatten: float = 0.8
## How strongly the table answers a BAM!, a heroic act and a secured location.
@export_range(0, 2, 0.05) var tisch_reaktion: float = 1.0
## The colour of the new turn runs over the table in this time.
@export_range(0.2, 2.0, 0.05, "suffix:s") var tisch_zugwechsel: float = 0.8
## The projection starts up before a new match is laid out; 0 leaves it out.
@export_range(0, 3, 0.05, "suffix:s") var tisch_hochfahren: float = 1.4
@export_group("Karten und Effekte")
## Multiplies normal and fast flight time, including the symbol hand-off.
@export_range(0.4, 2.0, 0.05) var flugzeit_faktor: float = 1.0
@export_range(0, 150, 1) var flugbogen: float = 46.0
@export_range(0.4, 2.0, 0.05) var effekt_radius: float = 1.0
@export_range(0.4, 2.0, 0.05) var effekt_dauer: float = 1.0
@export_group("Heldenwechsel")
## From the banner's first move outwards until the new hand lies still.
@export_range(0.2, 1.5, 0.02, "suffix:s") var swoosh_dauer: float = 0.5
## How far the cards smear sideways at full speed.
@export_range(0, 240, 2, "suffix:px") var swoosh_unschaerfe: float = 90.0
## How much smaller the hands are while they fly.
@export_range(0, 0.4, 0.01) var swoosh_zoom: float = 0.12
## Strength of the flash in the new hero's colour, on the cards only.
@export_range(0, 1, 0.02) var swoosh_farbe: float = 0.85
@export_group("Zugbanner")
## Flash behind the banner in the moment the bolt strikes; 0 shows none.
@export_range(0, 1.2, 0.05) var banner_blitz: float = 0.6
## How far portrait and name shoot beyond their size in the blow; 0 not at all.
@export_range(0, 2.5, 0.05) var banner_ausschlag: float = 1.0
## How hard portrait and name rattle afterwards; 0 lets them lie still.
@export_range(0, 2, 0.05) var banner_scheppern: float = 1.0
## How far portrait and lettering are redrawn on every beat of the flames; 0 lets them stand still.
@export_range(0, 3, 0.1) var banner_takt: float = 1.0
## Shake of the table in the blow; a BAM! has 0.24.
@export_range(0, 0.6, 0.01) var banner_wackeln: float = 0.3
@export_range(-40, 6, 1, "suffix:dB") var banner_lautstaerke: float = -1.0
@export_group("Spielaufbau")
## Laying out the table at the start of a match, until the first turn banner.
@export_range(1.0, 6.0, 0.1, "suffix:s") var aufbau_dauer: float = 3.0
## Least height of the fall in table units; every piece starts above the picture anyway.
@export_range(4, 30, 0.5) var aufbau_hoehe: float = 12.0
## How much farther away the camera starts: 0 stands still.
@export_range(0, 0.3, 0.01) var aufbau_kamera: float = 0.06
@export_group("Karten in der Hand")
## Rounding of the corners on a card 192 px wide; every other size follows in proportion.
@export_range(0, 24, 0.5, "suffix:px") var karten_ecken: float = 10.0
## The soft shadow below a card.
@export_range(0, 1.6, 0.05) var karten_schatten: float = 1.0
## Largest lean towards the pointer, reached at the edge of the card.
@export_range(0, 30, 0.5, "degrees") var karten_neigung: float = 11.0
## How quickly the lean follows the pointer.
@export_range(2, 40, 1) var karten_neigung_tempo: float = 14.0
@export_range(0, 3, 0.05) var karten_schimmer: float = 1.0
## Which shimmer (CardFoil.KINDS). Later achievements unlock more of them.
@export_enum("seidenglanz", "hologramm") var karten_schimmer_art: String = "seidenglanz"
## Bright rim of the raised card, and the light around it.
@export_range(0, 6, 0.25, "suffix:px") var karten_leuchtrand: float = 2.0
@export_range(0, 1.5, 0.05) var karten_leuchten: float = 0.7
@export_group("Karte nachziehen")
## From the deck into the hand.
@export_range(0.2, 1.5, 0.01, "suffix:s") var ziehen_dauer: float = 0.6
## Turning over, shortly before the hand.
@export_range(0.08, 0.8, 0.01, "suffix:s") var ziehen_umdrehen: float = 0.25
@export_range(0, 260, 5, "suffix:px") var ziehen_bogen: float = 110.0
## Pause between several drawn cards.
@export_range(0, 0.5, 0.01, "suffix:s") var ziehen_abstand: float = 0.09
@export_range(0, 1.5, 0.05) var ziehen_lichtreflex: float = 0.65
@export_range(-40, 6, 1, "suffix:dB") var ziehen_lautstaerke: float = -13.0
@export_group("Karte ausspielen")
## From the click until the card lies in the storyline, drawing back included. The mode
## "Schnell" of the play animation takes two thirds of it.
@export_range(0.15, 1.2, 0.01, "suffix:s") var ausspielen_dauer: float = 0.38
## Drawing back: how long, and how far away from the storyline.
@export_range(0, 0.3, 0.01, "suffix:s") var ausholen_dauer: float = 0.07
@export_range(0, 120, 2, "suffix:px") var ausholen_weg: float = 30.0
@export_range(0, 400, 5, "suffix:px") var ausspielen_bogen: float = 130.0
## Largest lean of the card against the wind.
@export_range(0, 60, 1, "degrees") var ausspielen_neigung: float = 24.0
@export_range(0, 1.5, 0.05) var ausspielen_lichtreflex: float = 0.6
## How far the neighbouring cards jump, and until they are still again.
@export_range(0, 30, 0.5, "suffix:px") var nachbarn_ruckeln: float = 6.0
@export_range(0.04, 0.6, 0.01, "suffix:s") var nachbarn_ruckeln_dauer: float = 0.12
## Shake of the table at the landing; a BAM! has 0.24.
@export_range(0, 0.3, 0.005) var ausspielen_wackeln: float = 0.035
## Volume of the air on the way and of the landing.
@export_range(-40, 6, 1, "suffix:dB") var ausspielen_wusch: float = -12.0
@export_range(-40, 6, 1, "suffix:dB") var ausspielen_lautstaerke: float = -5.0
@export_group("Figur anfassen")
## Light on the figure below the pointer.
@export_range(0, 2, 0.05) var greif_leuchten: float = 1.0
## How high the figure hangs above the table; it is 1.9 table units tall.
@export_range(0, 2, 0.05) var anheben_hoehe: float = 0.8
## From the press to the top of the first swing of the spring.
@export_range(0.03, 0.4, 0.01, "suffix:s") var anheben_dauer: float = 0.1
## How far that swing goes beyond the height: 0 stops at once, 0.3 bounces clearly.
@export_range(0, 0.6, 0.01) var anheben_federn: float = 0.2
@export_range(-40, 6, 1, "suffix:dB") var anheben_lautstaerke: float = -14.0
## Largest lean while the mouse is shaken.
@export_range(0, 60, 1, "degrees") var pendel_neigung: float = 32.0
## Swings per second.
@export_range(0.5, 5, 0.1, "suffix:Hz") var pendel_tempo: float = 1.9
## How soon the swinging dies away: 0.05 swings on for long, 1 not at all.
@export_range(0.02, 1, 0.01) var pendel_daempfung: float = 0.2
## From letting go until the foot touches the table.
@export_range(0.05, 0.6, 0.01, "suffix:s") var absetzen_dauer: float = 0.14
@export_range(-40, 6, 1, "suffix:dB") var absetzen_lautstaerke: float = -4.0
## The small bounce after it.
@export_range(0, 0.6, 0.01, "suffix:s") var nachfedern_dauer: float = 0.22
@export_range(0, 0.4, 0.01) var nachfedern_hoehe: float = 0.1
## Back to where it was taken, over the way to a neighbouring location.
@export_range(0.1, 1.2, 0.01, "suffix:s") var zurueck_dauer: float = 0.42
@export_group("Figuren auf Holo-Podesten")
## Light of the stand, and in the turn of its hero.
@export_range(0, 2, 0.05) var podest_licht: float = 0.8
@export_range(0, 3, 0.05) var podest_licht_zug: float = 1.25
## A blow turns the picture on its stand: back first, then through it. The one that is hit
## turns away. Seconds until the picture has swung back once.
@export_range(0, 80, 1, "degrees") var schlag_ausholen: float = 34.0
@export_range(0, 90, 1, "degrees") var schlag_drehung: float = 62.0
@export_range(0, 80, 1, "degrees") var schlag_wegdrehen: float = 40.0
@export_range(0.05, 0.8, 0.01, "suffix:s") var schlag_nachschwingen: float = 0.24
## Mist around the enemies.
@export_range(0, 1.5, 0.05) var nebel_staerke: float = 1.0
@export_group("Tiefenunschärfe")
## Largest blur in thousandths of the screen height, and the way to it in hundredths.
@export_range(0, 25, 0.5) var tiefe_unschaerfe: float = 6.5
@export_range(5, 80, 1) var tiefe_verlauf: float = 32.0
@export_group("Symbole auf Bedrohungen")
## From the hero to the field, the stamp included.
@export_range(0.1, 1.0, 0.01, "suffix:s") var stein_dauer: float = 0.3
@export_range(0, 4, 0.05) var stein_bogen: float = 1.2
## Lean and turn on the way; the piece always lands straight.
@export_range(0, 80, 1, "degrees") var stein_neigung: float = 30.0
@export_range(-180, 180, 1, "degrees") var stein_drehung: float = -50.0
## The tokens of the civilians and thugs are 0.09 thick.
@export_range(0.02, 0.3, 0.01) var stein_dicke: float = 0.09
@export_range(-40, 6, 1, "suffix:dB") var stein_lautstaerke: float = -5.0
## Glittering of a single symbol.
@export_range(0, 1, 0.05) var stein_glitzern: float = 0.8
@export_range(0.1, 1.0, 0.01, "suffix:s") var stein_glitzern_dauer: float = 0.34
## How high the far edge of the card jumps, and until it is down again.
@export_range(0, 0.6, 0.01) var karte_zucken: float = 0.15
@export_range(0.04, 0.4, 0.01, "suffix:s") var karte_zucken_dauer: float = 0.12
@export_group("Bedrohungen schräg hingelegt")
## The most a card is turned; each location has its own share of it (LocationView.TILTS).
@export_range(0, 12, 0.5, "degrees") var karte_schraeg: float = 6.0
@export_group("Symbolfelder anklicken")
@export_range(0, 2, 0.05) var feld_leuchten: float = 1.0
## How opaque the field below the mouse already shows its symbol.
@export_range(0, 1, 0.05) var feld_vorschau: float = 0.75
## How far beside a field a click still counts, in table units (a field is 1.2 wide).
@export_range(0, 0.4, 0.01) var feld_spielraum: float = 0.09
@export_group("Aktionen ohne Wartezeit")
## How much faster an animation runs while the next one waits for the same figure or token.
@export_range(1.0, 3.0, 0.05) var fluss_tempo: float = 1.6
## Taken tokens leave a gap for this long, so that the next click hits what is seen there.
@export_range(0.1, 1.5, 0.05, "suffix:s") var reihe_pause: float = 0.45
## The remaining tokens closing up afterwards.
@export_range(0.05, 0.6, 0.01, "suffix:s") var reihe_dauer: float = 0.17
## A second click on the same enemy within this time counts as a double click, not as a new attack.
@export_range(0, 0.6, 0.01, "suffix:s") var doppelklick_sperre: float = 0.2
## Change of the symbols in the preview from one hand card to the next.
@export_range(0.0, 0.4, 0.01, "suffix:s") var vorschau_dauer: float = 0.11
@export_group("Treffer und Rettung")
## The crisis token on its way to the chosen hero.
@export_range(0.05, 0.8, 0.01, "suffix:s") var krise_flug: float = 0.26
## The light of a blow: size (1 is about one figure), length and shake of the table.
@export_range(0.4, 2.0, 0.05) var treffer_groesse: float = 1.0
@export_range(0.15, 0.8, 0.01, "suffix:s") var treffer_dauer: float = 0.34
@export_range(0, 0.3, 0.01) var treffer_wackeln: float = 0.05
## How long a beaten thug and a rescued civilian fly to their mission.
@export_range(0.08, 0.6, 0.01, "suffix:s") var spur_dauer: float = 0.2
@export_range(0.15, 0.9, 0.01, "suffix:s") var rettung_dauer: float = 0.34
@export_group("Aktionsknöpfe")
## How far a button comes out below the pointer, and while its targets are open.
@export_range(0, 20, 0.5, "suffix:px") var knopf_anheben: float = 11.0
@export_range(0, 24, 0.5, "suffix:px") var knopf_ausfahren: float = 18.0
## How much smaller a button gets while it is held down.
@export_range(0, 0.2, 0.005) var knopf_druck: float = 0.09
## How much the symbol grows on a button that has come out.
@export_range(0, 0.6, 0.02) var knopf_symbol: float = 0.2
## 0 stops dead, 1 swings for long.
@export_range(0, 1, 0.05) var knopf_federung: float = 0.6
## Growth of the symbol that comes off a used button; 0 shows none.
@export_range(0, 2, 0.05) var knopf_echo: float = 1.0
## The list of targets unfolds in this time; the targets follow this far apart.
@export_range(0.05, 0.5, 0.01, "suffix:s") var auswahl_dauer: float = 0.18
@export_range(0, 0.12, 0.005, "suffix:s") var auswahl_staffel: float = 0.035
@export_range(-40, 6, 1, "suffix:dB") var knopf_ticken: float = -14.0
@export_range(-40, 6, 1, "suffix:dB") var knopf_klick: float = -4.0
@export_group("Auswahl auf dem Tisch")
## Height of the arrow over a choice, in table units (a figure is 1.9 high).
@export_range(0.5, 2.5, 0.05) var pfeil_groesse: float = 1.35
## How high its tip floats over the card, and how far it goes up and down from there.
@export_range(0, 2, 0.02) var pfeil_hoehe: float = 0.42
@export_range(0, 0.8, 0.02) var pfeil_schweben: float = 0.16
## Once down and up again.
@export_range(0.4, 5, 0.1, "suffix:s") var pfeil_takt: float = 1.9
## The location below the mouse comes this far off the table.
@export_range(0, 0.6, 0.01) var pfeil_karte_heben: float = 0.18
@export_group("Bot")
## Pause once the table has come to rest, and for how long the choice can then be seen.
@export_range(0, 3, 0.05, "suffix:s") var bot_denkpause: float = 0.55
@export_range(0, 3, 0.05, "suffix:s") var bot_zeigen: float = 0.5
@export_group("Online")
## For how long the choice of a player at another screen can be seen before it happens here.
@export_range(0, 2, 0.05, "suffix:s") var mitspieler_zeigen: float = 0.35
@export_group("Figuren")
## Walking to a neighbouring location, take-off to rest; longer ways take a little longer.
@export_range(0.2, 1.2, 0.02, "suffix:s") var laufen_dauer: float = 0.46
@export_range(0, 3, 0.05) var laufen_hoehe: float = 1.1
## Stagger, fall and impact of a knocked-out hero.
@export_range(0.3, 2.0, 0.05, "suffix:s") var ko_dauer: float = 0.8
@export_range(0.2, 1.5, 0.05, "suffix:s") var aufstehen_dauer: float = 0.55
@export_group("Schurkenkarte aufdecken")
## From the deck to the impact, and from there to the first step of the card. Both together
## should stay below a second.
@export_range(0.15, 1.2, 0.01, "suffix:s") var aufdecken_dauer: float = 0.42
@export_range(0.05, 0.8, 0.01, "suffix:s") var aufdecken_nachhall: float = 0.32
## How large the card hangs above its place before it comes down; 1 is its size there.
@export_range(1, 1.8, 0.01) var aufdecken_groesse: float = 1.24
@export_range(0, 60, 1, "degrees") var aufdecken_neigung: float = 26.0
@export_range(0, 1.5, 0.05) var aufdecken_lichtreflex: float = 0.55
## How dark the screen gets in the impact, and how soon the light is back.
@export_range(0, 0.9, 0.01) var aufdecken_abdunkeln: float = 0.42
@export_range(0.05, 0.8, 0.01, "suffix:s") var aufdecken_aufhellen: float = 0.26
## The wave that runs out from under the card; 0 shows none.
@export_range(0, 2, 0.05) var aufdecken_druckwelle: float = 1.0
## Shake of the table; a BAM! has 0.24.
@export_range(0, 0.5, 0.01) var aufdecken_wackeln: float = 0.12
## Volume of the air on the way and of the impact.
@export_range(-40, 6, 1, "suffix:dB") var aufdecken_wusch: float = -10.0
@export_range(-40, 6, 1, "suffix:dB") var aufdecken_lautstaerke: float = -2.0
@export_group("BAM!")
## The villain draws back for this long, then stamps.
@export_range(0.04, 0.4, 0.01, "suffix:s") var bam_ausholen: float = 0.1
## The picture stands still in the impact.
@export_range(0, 0.25, 0.01, "suffix:s") var bam_standbild: float = 0.07
## The whole blow, drawing back included.
@export_range(0.5, 2.0, 0.05, "suffix:s") var bam_dauer: float = 0.95
@export_range(0.4, 2.0, 0.05) var bam_symbolgroesse: float = 1.0
## How far the heroes who are hit slide back, in table units (a figure is 1.6 wide).
@export_range(0, 2, 0.05) var bam_rueckstoss: float = 0.75
## Pause after the blow from the second BAM! of a villain on; the first waits until it is read.
@export_range(0, 2, 0.05, "suffix:s") var bam_lesepause: float = 0.3
## Every shake of the picture; 0 switches them off.
@export_range(0, 2, 0.05) var wackeln_staerke: float = 1.0
@export_group("Besiegt")
@export_range(0.2, 1.5, 0.05, "suffix:s") var riss_dauer: float = 0.65
## The villain's last hit, from the hero's swing until the end screen.
@export_range(1.0, 4.0, 0.05, "suffix:s") var finale_dauer: float = 2.0
## Speed during the slow motion; 1 is no slow motion.
@export_range(0.05, 1.0, 0.01) var finale_zeitlupe: float = 0.15
## How close the camera comes: 0 stays, 0.8 fills the picture with the location.
@export_range(0, 0.8, 0.02) var finale_kamera: float = 0.6
## How long the note beside a freed place stays.
@export_range(1.0, 6.0, 0.1, "suffix:s") var hinweis_dauer: float = 2.6
@export_group("Spielende")
## Length of the impact pictures before the end screen; 1 is half a second for a victory and
## almost a second for a defeat.
@export_range(0.5, 2.0, 0.05) var impact_dauer: float = 1.0
@export_range(-40, 6, 1, "suffix:dB") var impact_lautstaerke: float = -1.0
