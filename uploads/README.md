# Karten-Upload / Artwork Inbox

Alle neuen Kartenbilder und Porträts können direkt in diesen Ordner hochgeladen werden. Keine einzelnen Heldenordner nötig.

## Dateinamen

- `Spider_Man_1.png` bis `Spider_Man_12.png`: Heldenkarten.
- `Spider_Man_portrait.png` oder `Spider_Man_back.png`: Porträt/Kartenrückseite (bei eindeutiger Zuordnung).
- `Cloak_12_starterhand.webp`: Der Zusatz `_starterhand` markiert eine garantierte Starthandkarte (`starting_hand` in den Daten).
- PNG, WebP und JPEG sind möglich. Originaldateinamen können beibehalten werden, wenn Charakter und Kartennummer eindeutig erkennbar sind.
- Bei Schurken bitte nach Möglichkeit Masterplan, Threat und Dashboard im Dateinamen unterscheiden.

## Verarbeitung

Nach dem Upload ChatGPT bitten, die Dateien zu sortieren. Heldenkarten gehören nach `assets/heroes/<id>/cards/`, Porträts nach `assets/heroes/<id>/portrait.<ext>`. Schurkenbilder werden anhand der bestehenden Daten und Assetstruktur zugeordnet. Neue Charaktere benötigen außerdem die passenden JSON-Definitionen und gegebenenfalls Spezialeffekte im Regelcode.

Keine vorhandenen Assets ohne Prüfung überschreiben. Unklare Dateien in diesem Ordner lassen und melden. Erfolgreich zugeordnete Dateien können beim Sortieren aus diesem Ordner entfernt werden.

Dieser Ordner ist eine manuell verarbeitete Inbox, kein automatischer Import in das Spiel. Die Datei `.gdignore` sorgt dafür, dass Godot ihn beim Import überspringt. Was im Spiel erscheinen soll, muss deshalb nach `assets/` einsortiert werden.

## Weitere Assets

Location-Bilder werden nach `assets/textures/locations/` einsortiert und in `data/locations/` referenziert. Identische Upload-Kopien können nach Prüfung des Git-Blob-SHA entfernt werden. Schriftdateien und Treffergeräusche gehören nach `assets/fonts/` beziehungsweise `assets/audio/`. Bitte nur Dateien hochladen, für die die notwendigen Nutzungsrechte vorliegen.

UI-Logo: `assets/gui/brand_logo.png`. Standard-Sounds für Rettung und Zugbanner: `assets/audio/rescue.mp3` und `assets/audio/turn.mp3`.

Die Gestaltungsvorlagen des HUD-Pakets (PSD/SVG, `Texture-Map.json`, Referenzporträts, Anleitung `START.txt`) liegen unter `design/hud/`; Godot ignoriert den Ordner ebenfalls. Die fertigen Texturen stehen in `assets/gui/hud/`.
