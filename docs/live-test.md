# MU Studio in Godot 4.8

## Auf dem Windows-PC einrichten

1. [Live-Test.cmd auf GitHub öffnen](https://github.com/Shxn15/marvelunited/blob/codex/live-test/Live-Test.cmd), **Download raw file** wählen und die heruntergeladene Datei per Doppelklick starten. Du brauchst GitHub Desktop oder Git für Windows. Dein normales Projekt kann auf deinem bisherigen Branch bleiben.
2. Beim ersten Mal lädt das Programm eine eigene Kopie herunter. Plane für Git, Spiel und den ersten Import mehrere GB Platz ein. Danach zeigt der Explorer die richtige Datei an.
3. Im Godot-4.8-Projektmanager auf **Importieren** klicken und die markierte Datei **project.godot** auswählen. Du kannst im Explorer auch diesen Ordner öffnen und die Datei in den Projektmanager ziehen.

   `%LOCALAPPDATA%\MarvelUnited-Live\Projekt`

4. **Marvel United – Live-Test** öffnen und den Import abwarten. Unten im Editor auf **MU Studio** klicken. **Aktuell** und eine kurze Commit-ID bestätigen den ersten Abruf. Danach genügt es, dieses Projekt zu öffnen.

Die Installation braucht keine Administratorrechte und richtet keinen Hintergrunddienst ein. Ein zweiter Start der CMD öffnet den Ordner wieder. Bei abgebrochenem Download prüfe den vorhandenen Ordner und benenne ihn bei Bedarf vor einem neuen Versuch um.

## Bestehende Live-Test-Kopie einmalig aktualisieren

Falls der Schalter nach der ersten Installation ausgegraut ist oder Auto-Sync wegen `project.godot` anhält, schließe Godot vollständig.
Öffne GitHub Desktop und wähle **File → Add Local Repository…**.
Füge den Ordner `%LOCALAPPDATA%\MarvelUnited-Live\Projekt` hinzu (Windows kann die Variable im Dateidialog auflösen).
Wähle die hinzugefügte Testkopie. Kontrolliere **Current branch = codex/live-test** und **No local changes**.
Falls ausschließlich `project.godot` als geändert angezeigt wird, prüfe den Diff. Bei der automatischen Godot-4.8-Formatierung wurden nur der Standardkommentar und die Reihenfolge der bestehenden Einstellungen geändert. Wenn du selbst keine Einstellungen geändert hast, kannst du diesen Formatierungs-Diff nach dem Schließen Godots einmalig mit **Discard Changes…** zurücksetzen. Bewahre bewusste Änderungen separat auf. Klicke **Fetch origin**, danach **Pull origin**, sofern angeboten. Falls GitHub Desktop eigene Änderungen oder abweichende Commits meldet, halte an und sichere deine Arbeit.
Öffne anschließend das vorhandene Live-Test-Projekt in Godot 4.8 erneut.
Eine Neuinstallation und ein erneuter Download aller Spielinhalte sind unnötig. Die Projektdatei ist im Ausgabeformat von Godot 4.8 gespeichert. Git prüft weiterhin sämtliche Änderungen einschließlich `project.godot`.

Mit aktiviertem Schalter und **Aktuell · <Commit-ID>** ist die automatische Prüfung bereit. Bei einer deaktivierten Erkennung fahre mit der Maus über die Meldung. Der Tooltip zeigt den konkreten Grund und den geöffneten Ordner.

## Sofort ausprobieren

- **Tisch** drücken. Unter **Live testen** zum Beispiel **Hauptlicht** oder **Sichtfeld** auswählen. Am Schieberegler ziehen und auf das Spielbild schauen.
- Mit **F8** stoppen. **Kartenflug**, **Angriff** oder **BAM!** wiederholen den Effekt automatisch. Änderungen an Dauer und Größe erscheinen beim nächsten Durchlauf. In **Helden** kannst du die Neigung und das Schweben des Porträts einstellen. **Hauptmenü** und **Schurken** sind separate Vorschauen.
- **Live-Werte zurücksetzen** stellt die gespeicherten Werte wieder her. Reglerwerte bleiben bis zum Zurücksetzen oder Schließen des Editors im Speicher. Sie werden über Godots Debugger an F5 und die Vorschauen gesendet. Eine separat gestartete EXE erhält diese Werte nicht.
- **F5** startet das ganze Spiel. Test-Spielstände und Einstellungen liegen in einem eigenen Godot-Benutzerordner. Die Szenen im Ordner `editor_previews` kannst du auch einzeln mit **F6** starten. Beim Tisch gibt es im Inspektor die Option **Stadt**.
- **Design bearbeiten** pausiert den Sync und öffnet das gemeinsame Profil `design/studio.tres`. Dort kannst du auch Farben ändern. Speichere dauerhafte Entwürfe möglichst in deiner eigenen Arbeitskopie mit Studio-Code. Notiere für eine gemeinsame Änderung den Reglernamen und Wert. Das Studio lädt nichts hoch.

## Ein neues Update testen

Der Testbranch **codex/live-test** basiert auf **codex/code-cleanup**. Für einen Live-Test müssen Änderungen auf **codex/live-test** veröffentlicht sein. Der Sync übernimmt keine fremden Branches und führt keine Branches automatisch zusammen. Der lokale Branch **daniel-development** bleibt unabhängig.

Das Plugin prüft bei geöffnetem Editor alle zehn Sekunden. Pro Prüfung kann nur ein Abruf laufen. Bei **Update bereit** erst deine Runde beenden oder mit **F8** stoppen. Warte die Aktualisierung und den Import ab und starte mit **F5**. Änderungen am Plugin oder an den Projekteinstellungen erfordern erneutes Öffnen des Projekts. Eine laufende Partie übernimmt keinen neuen Spielcode.

| Meldung | Was du tun kannst |
| --- | --- |
| Aktuell | Die angezeigte Version ist lokal vorhanden. |
| Abruf fehlgeschlagen | Internet prüfen. Bei aktiviertem Auto-Sync versucht das Studio es erneut. |
| Angehalten | Mit der Maus über die Meldung gehen. Eigene Änderungen sichern. Erst nach Klärung Auto-Sync wieder einschalten. |
| Lokales Studio | Außerhalb der eingerichteten Windows-Kopie sind die Vorschauen verfügbar. Es wird kein Git ausgeführt. |

**Jetzt prüfen** löst auch bei ausgeschaltetem Timer eine einzelne Prüfung einschließlich sicherer Aktualisierung aus. Zum dauerhaften Beenden die Testkopie schließen. Auto-Sync startet beim nächsten Öffnen der eingerichteten Kopie wieder. Nur verwenden, solange du dem Code auf dem Testbranch vertraust. Auch Editor-Plugins können sich ändern.

## Schutz und Grenzen

Nur der eingerichtete Ordner mit lokaler Markierung, passender Quelle und dem richtigen Branch wird synchronisiert. Git lädt den neuen Stand zuerst in eine getrennte Referenz. Vor dem Fast-Forward prüft das Plugin erneut auf lokale Änderungen, eigene Commits und laufende Git-Vorgänge. Es führt weder Reset noch Stash noch Push aus. Neue, nicht ignorierte Dateien blockieren Updates. Git darf kollidierende ignorierte Dateien nicht überschreiben.

Das Plugin prüft auch von Godot gemeldete ungespeicherte Szenen und Skripte. Fremde Programme und noch nicht gespeicherte Ressourcen kann es nicht zuverlässig erkennen. Die Testkopie deshalb nur einmal öffnen, zum Experimentieren die Live-Regler verwenden und vor regulären Dateiänderungen pausieren.

## Entwicklerchecks

Nach dem Import mit Godot 4.8 prüfen `python tools/test_live_sync.py` (einschließlich Windows-Pfadtest) und `godot --headless --script res://tests/studio_test.gd` den Transport bzw. die Vorschauen. Der Git-Test verwendet temporäre lokale Repositories. Die Windows-CI öffnet und speichert das Projekt mit `tools/test_sync_editor.py` zweimal im Headless-Editor und versucht denselben Test zweimal mit grafischem Editor. Jeder erfolgreiche Durchlauf verlangt byte-identische Projektdateien, einen sauberen Git-Status und einen erfolgreichen GitHub-Abruf bei eingeschaltetem Timer. Fehlende Grafikunterstützung auf dem Testrechner wird ausdrücklich gemeldet. Für Python kann die Umgebungsvariable `GODOT` auf die Konsolen-EXE zeigen. Für die Spieltests gelten weiterhin `python3 tools/check_code.py` und `bash tools/run_tests.sh`. Das Live-Projekt trägt eigene 4.8-Einstellungen. Diese dürfen nicht ungeprüft in die 4.3-Buildkonfiguration übernommen werden.
