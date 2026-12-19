pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Gibt dem Login-Bildschirm Bild und Aussehen weiter. Der Login läuft als eigener Benutzer und
// darf nicht ins Home sehen; deshalb liegt beides in einem Ordner, den der Installer anlegt.
Singleton {
    id: wurzel

    readonly property string ordner: "/var/lib/orchard-aussehen/orchard"
    readonly property string bild: Bild.datei === Bild.mitgeliefert ? "" : Bild.datei
    readonly property string inhalt: JSON.stringify({
        sprache: Einstellungen.wert("sprache"),
        optik: Einstellungen.wert("optik"),
        bewegung: Einstellungen.wert("bewegung"),
        bild: {
            datei: bild === "" ? "" : ordner + "/bild"
        }
    })
    onBildChanged: verzug.restart()
    onInhaltChanged: verzug.restart()

    Timer {
        id: verzug
        running: true
        interval: 3000
        onTriggered: Quickshell.execDetached(["sh", "-c", 'cd "$1" 2>/dev/null && [ -w . ] || exit 0; umask 022\nif [ -n "$2" ]; then cmp -s -- "$2" bild || { cp -- "$2" bild.neu && chmod 644 bild.neu && mv bild.neu bild; }; fi\nprintf "%s" "$3" >einstellungen.neu && mv einstellungen.neu einstellungen.json', "sh", wurzel.ordner, wurzel.bild, wurzel.inhalt])
    }
}
