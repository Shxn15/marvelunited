# TV-Modus: Handys als Controller

Der PC hängt am Fernseher, gespielt wird mit dem Handy. Ein Handy spielt alle Helden, zwei bis vier
Handys spielen jeweils ihren eigenen. Helden, die niemand hat, übernimmt der Bot.

## Verbinden

1. PC und Handy ins gleiche Heimnetz bringen. Der PC darf auch per Kabel am Router hängen.
2. Im Hauptmenü unten oder im Pause-Menü **TV-MODUS** öffnen.
3. Den Code mit der Handykamera scannen und den Link antippen.
4. **Android:** einmal auf **LOS GEHT’S** tippen, dann füllt das Bild das ganze Handy.
   **iPhone:** im Browser auf Teilen, dann **Zum Home-Bildschirm**. Vom neuen Symbol gestartet sieht es
   aus wie eine App.

Sobald alle bereit sind, schließt sich das Fenster am Fernseher von selbst. Noch jemand möchte
mitspielen? Am Handy im Menü **WEITERES HANDY** antippen, der Code erscheint wieder.

Das Spiel merkt sich die Handys. Beim nächsten Start sind sie von selbst wieder da, solange der TV-Modus
an war. Geht ein Bildschirm aus oder fällt das WLAN kurz weg, verbindet sich das Handy neu und spielt
denselben Helden weiter. Ist jemand länger als 15 Sekunden weg, spielt so lange ein anderes Handy für ihn.

## Bedienen

Überall gilt dasselbe: **antippen schaut, hochziehen tut es, gedrückt halten liest vor.**

- **Auswahl:** Zur Seite wischen blättert durch die Helden, hochziehen nimmt ihn. Oben stehen die Plätze:
  antippen wechselt den Helden, gibt ihn dem Bot oder nimmt ihn heraus. **+** und **−** ändern die
  Teamgröße. Den Gegner und die Regeln wählt das erste Handy. Alle Handys blättern gleichzeitig, der
  Fernseher zeigt, wen jeder ansieht.
- **Karte spielen:** hochziehen. Links und rechts steht dabei, was sie bringt; am Fernseher schaut die
  Karte schon herein.
- **Bewegen und angreifen:** die Taste halten, den Daumen dahin schieben, wo der Ort oder der Gegner
  liegt, loslassen. Am Fernseher sitzt ein Rahmen um das Ziel. Wer lieber tippt: Taste kurz antippen,
  dann das Ziel antippen.
- **Joker:** antippen, dann die Taste, für die er einspringt. Fehlt ein Symbol, zeigt die Taste von
  selbst **MIT JOKER**.
- **SPEZIAL**, **ORTSAKTION** und **ZURÜCK** erscheinen nur, wenn sie gehen.
- **ZUG BEENDEN:** ein Tipp genügt. Ist noch etwas übrig, steht oben, was; dann die Taste kurz halten.
- **Umsehen:** Ein Ort oder die Mitte (Schurke und Missionen) angetippt, und die Kamera am Fernseher
  fährt hin. Noch einmal antippen, und sie ist zurück. Wischen geht zum Nachbarort. Zwei Finger drehen
  und zoomen. Die Kamera bewegt nur, wer am Zug ist.
- **Warten:** Die eigene Hand lässt sich weiter lesen. Die vier Gesichter schicken einen Ausruf auf den
  Fernseher.
- **Super Villain:** Ein Handy führt den Schurken und bekommt als einziges seine Karten: Masterplan
  antippen, dazu höchstens eine Schurkenkarte, **AUSSPIELEN**. Das Schloss oben zeigt ihm jederzeit seine
  Karten, den Helden ihre Heldenkarten. Wer den Schurken führt, ändert ihr im Menü.
- **Menü:** Protokoll, Bot spielt für mich, weiteres Handy, Speichern, Neu starten, Hauptmenü.

Wer am PC die Maus bewegt, hat dort sofort wieder die gewohnte Ansicht mit Karten und Tasten. Greift
jemand zum Handy, gehört der Fernseher wieder den Handys.

## Wenn es klemmt

- **Der Link lädt nicht:** Sind Handy und PC im selben Netz? Gastnetze trennen Geräte voneinander. Bei
  mehreren Netzen am PC auf **ANDERES NETZ** klicken und neu scannen. Fragt Windows nach einer
  Freigabe, reicht **Privates Netzwerk**.
- **„NEUER CODE NÖTIG“:** Am PC wurde **NEUER CODE** gewählt. Dann müssen alle noch einmal scannen.
- **„HIER IST PAUSE“:** Der Controller ist auf demselben Handy zweimal offen.

## Sicherheit

Die Verbindung bleibt im eigenen Heimnetz und ist nicht verschlüsselt. Nur wer den Code gesehen hat, kommt
hinein. **NEUER CODE** wirft alle hinaus, **TV-MODUS AUS** beendet den Zugriff ganz. Ein Handy bekommt nur
zu sehen, was es wissen darf, und kann nur antippen, was das Spiel ihm gerade anbietet.

## Für Entwickler

Aufbau und Regeln stehen in `docs/architecture.md` (Abschnitt „Phones as controllers“). Tests:
`tools/run_tests.sh tv_line_test tv_controller_test tv_pages_test`. Die Windows-Voreinstellung packt die
Dateien in `web/tv/` mit ein. Ein automatischer Test ersetzt nicht das Ausprobieren an einem echten Handy:
hochkant und quer, Bildschirm aus und wieder an, zwei Handys zugleich.
