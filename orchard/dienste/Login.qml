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
    // Eigenes Bild und Profilbild der Anmeldung (Einstellungen → Anmeldung) liegen als Kopie daneben.
    readonly property string eigenesBild: Einstellungen.wert("anmeldung.hintergrund", "bild") === "eigen" ? Bild.pfad(Einstellungen.wert("anmeldung.bild", "")) : ""
    readonly property string avatar: Einstellungen.wert("anmeldung.avatar", "buchstabe") === "bild" ? Bild.pfad(Einstellungen.wert("anmeldung.avatarBild", "") || Quickshell.env("HOME") + "/.face") : ""
    readonly property string inhalt: JSON.stringify({
        sprache: Einstellungen.wert("sprache"),
        optik: Einstellungen.wert("optik"),
        bewegung: Einstellungen.wert("bewegung"),
        bild: {
            datei: bild === "" ? "" : ordner + "/bild"
        },
        sperre: {
            uhrStil: Einstellungen.wert("sperre.uhrStil", "gross")
        },
        anmeldung: Object.assign({}, Einstellungen.wert("anmeldung", {}), {
            bild: eigenesBild === "" ? "" : ordner + "/anmeldung-bild",
            avatarBild: avatar === "" ? "" : ordner + "/avatar"
        })
    })
    onBildChanged: verzug.restart()
    onEigenesBildChanged: verzug.restart()
    onAvatarChanged: verzug.restart()
    onInhaltChanged: verzug.restart()

    Timer {
        id: verzug
        running: true
        interval: 3000
        onTriggered: Quickshell.execDetached(["sh", "-c", 'cd "$1" 2>/dev/null && [ -w . ] || exit 0; umask 022\nif [ -n "$2" ]; then cmp -s -- "$2" bild || { cp -- "$2" bild.neu && chmod 644 bild.neu && mv bild.neu bild; }; fi\nlege() { if [ -n "$1" ] && [ -f "$1" ]; then cmp -s -- "$1" "$2" || { cp -- "$1" "$2.neu" && chmod 644 "$2.neu" && mv "$2.neu" "$2"; }; else rm -f -- "$2"; fi; }\nlege "$4" anmeldung-bild\nlege "$5" avatar\nprintf "%s" "$3" >einstellungen.neu && mv einstellungen.neu einstellungen.json', "sh", wurzel.ordner, wurzel.bild, wurzel.inhalt, wurzel.eigenesBild, wurzel.avatar])
    }
}
