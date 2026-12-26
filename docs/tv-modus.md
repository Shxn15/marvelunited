# Ein Handy als Controller

Ein Spieler steuert alle Helden nacheinander. Der PC zeigt das 3D-Brett, die
Storyline und die Animationen auf dem Monitor oder Fernseher. Die Maus bleibt aktiv.

## Verbinden

1. PC und Handy ins gleiche Heimnetz bringen. Der PC kann auch per LAN am Router hängen.
2. Im Hauptmenü unten **TV-MODUS** öffnen. Während einer Partie geht das auch über das Zahnrad.
3. Den QR-Code mit der Handykamera scannen und den Link im Browser öffnen.
   Sobald das Handy gekoppelt ist, verschwindet der Code.
4. Die Teamgröße einstellen und die Helden in Zugreihenfolge antippen.
   Ein weiterer Tipp auf ein gewähltes Porträt entfernt es.
5. Mit **Weiter** zur Schurkenauswahl wechseln. Die Sinister Six stehen dort als eigene Kachel. Ein Tipp auf den gewählten Namen
   unten zeigt die Sonderregel und den BAM!-Effekt. **Spielen** startet die Partie.

## Am Zug

- Im Querformat haben die Karten am meisten Platz. Gedrückt halten zeigt die
  ganze Karte und den deutschen Text. Nach oben wischen spielt sie aus.
  Alternativ kurz tippen und **Ausspielen** wählen.
- **Brett** zeigt vor dem Ausspielen die Lage an den Orten. Nach dem Ausspielen
  öffnet es sich automatisch. **Hand** zeigt dann die übrigen Handkarten.
- Links oder rechts das Aktionssymbol und dann ein grün markiertes Ziel antippen.
  Bei mehreren Möglichkeiten folgt eine Auswahl. Derselbe Symbolknopf hebt die
  Auswahl auf. Wer gezielt einen Joker einsetzen möchte, wählt zuerst **Joker**.
- Ohne ausgewählte Aktion öffnet ein Tipp auf einen Ort dessen Beschreibung.
  Die Mitte zeigt den Missionsfortschritt. **Verlauf** zeigt die letzten Ereignisse.
- Bei Schaden die gewünschte Karte antippen und **Abwerfen** bestätigen.
  Im Schurkenzug überspringt **Weiter** die aktuelle Einblendung oder Animation.
  Entscheidungen bleiben offen, bis du ein Ziel wählst.
- **Zug beenden** übergibt an den nächsten Helden oder Schurken.
  **Ortsaktion** nutzt zusätzlich den verfügbaren Zugende-Effekt.
  Rückgängig und Warnungen beachten die Einstellungen der PC-Partie.

## Verbindung und Datenschutz

Der PC erzeugt den QR-Code lokal. Die Verbindung nutzt unverschlüsseltes HTTP
im privaten IPv4-Netz. Nur im vertrauten Heimnetz verwenden. Es ist keine
Portweiterleitung nötig. Der erste Browser erhält ein Sitzungscookie, der
QR-Code ist damit verbraucht. Im selben Browser lässt sich die Seite neu laden.
Bei einem Gerätewechsel **TV-Modus → Neu koppeln** wählen. **TV-Modus aus**
oder das Schließen des Spiels beendet den Zugriff.

Wenn der Link nicht lädt, die angezeigte Netzwerkadresse prüfen. Bei mehreren
Adaptern **Netzwerk wechseln** wählen und den neuen Code scannen. Gastnetze
können direkte Verbindungen zwischen Geräten verhindern. Eine eventuelle
Windows-Freigabe für das Spiel auf private Netzwerke begrenzen.

## Technische Prüfung

Nach dem Godot-Import prüft `tools/run_tests.sh tv_controller_test` die
Kopplung, die Menüs, die erlaubten Aktionen, Kartenentscheidungen und das
Verwerfen veralteter Eingaben. Die Windows-Voreinstellung packt die Dateien
in `web/tv/` mit ein. Ein Test am Gerät sollte die Heldenauswahl im Hochformat,
die Hand im Querformat, den Wechsel nach einer Sperrbildschirmpause, ein
unbeabsichtigtes kurzes Wischen und das erneute Koppeln im Spiel abdecken.
