import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Speicher: Belegung der Platte, was Platz braucht, Aufräumen mit Rückfrage.
// Pakete räumt pacman im Terminal auf und fragt dort selbst nach; alles andere betrifft nur eigene Dateien.
ColumnLayout {
    id: wurzel

    property var d: null
    readonly property bool laedt: abfrage.running
    spacing: 4

    function lies() {
        if (!abfrage.running)
            abfrage.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["orchard-system", "speicher"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.d = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: leeren
        onExited: wurzel.lies()
    }
    function leere(was) {
        if (leeren.running)
            return;
        leeren.command = ["orchard-system", "leere", was];
        leeren.running = true;
    }
    function groesse(b) {
        const z = (v, n) => v.toLocaleString(Sprache.gebiet, "f", n);
        return b >= 1e12 ? z(b / 1e12, 2) + " TB" : b >= 1e9 ? z(b / 1e9, 1) + " GB" : b >= 1e6 ? z(b / 1e6, 0) + " MB" : b >= 1e3 ? z(b / 1e3, 0) + " kB" : z(b, 0) + " B";
    }
    function teil(id) {
        return wurzel.d ? wurzel.d.teile.find(t => t.id === id) : undefined;
    }
    readonly property var namen: ({
            paketcache: [Sprache.t("Alte Pakete", "Old packages"), Sprache.t("Heruntergeladene Updates, für ein Zurück", "Downloaded updates, kept for going back"), "inventory_2"],
            papierkorb: [Sprache.t("Papierkorb", "Trash"), "", "delete"],
            vorschaubilder: [Sprache.t("Vorschaubilder", "Thumbnails"), Sprache.t("Entstehen bei Bedarf neu", "Recreated when needed"), "photo_library"],
            cache: [Sprache.t("Zwischenspeicher der Programme", "App caches"), Sprache.t("~/.cache, mit Vorschaubildern", "~/.cache, including thumbnails"), "cached"],
            downloads: [Sprache.t("Downloads", "Downloads"), "", "download"]
        })

    Repeater {
        model: wurzel.d ? wurzel.d.platten : []
        ColumnLayout {
            id: platte
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Schrift {
                    Layout.fillWidth: true
                    font.weight: Font.DemiBold
                    text: (platte.modelData.ort === "/" ? Sprache.t("Systemplatte", "System disk") : Sprache.t("Persönlicher Ordner", "Home folder"))
                }
                Schrift {
                    leise: true
                    font.features: ({ tnum: 1 })
                    text: wurzel.groesse(platte.modelData.frei) + Sprache.t(" frei von ", " free of ") + wurzel.groesse(platte.modelData.groesse)
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 12
                radius: 6
                color: Optik.erhoben
                border.width: 1
                border.color: Optik.linie
                Rectangle {
                    readonly property real anteil: platte.modelData.groesse > 0 ? platte.modelData.belegt / platte.modelData.groesse : 0
                    width: Math.max(height, parent.width * anteil)
                    height: parent.height
                    radius: 6
                    color: anteil > 0.9 ? Optik.warnung : Optik.akzent
                }
            }
        }
    }
    Schrift {
        visible: wurzel.d === null
        leise: true
        text: Sprache.t("Messe …", "Measuring …")
    }

    Ueberschrift {
        visible: wurzel.d !== null
        text: Sprache.t("Was Platz braucht", "What takes up space")
    }
    Repeater {
        model: wurzel.d ? wurzel.d.teile.slice().sort((a, b) => b.groesse - a.groesse) : []
        Zeile {
            id: z
            required property var modelData
            readonly property var n: wurzel.namen[modelData.id] ?? [modelData.id, "", "folder"]
            symbol: n[2]
            titel: n[0]
            zeile: [(modelData.ganz ? "" : Sprache.t("mindestens ", "at least ")) + wurzel.groesse(modelData.groesse), n[1]].filter(t => t !== "").join(" · ")
            Bestaetigen {
                visible: z.modelData.id === "papierkorb" && z.modelData.groesse > 8192
                text: Sprache.t("Leeren", "Empty")
                frage: Sprache.t("Endgültig löschen?", "Delete for good?")
                ja: Sprache.t("Löschen", "Delete")
                onBestaetigt: wurzel.leere("papierkorb")
            }
            Bestaetigen {
                visible: z.modelData.id === "vorschaubilder" && z.modelData.groesse > 0
                text: Sprache.t("Leeren", "Empty")
                gefahr: false
                onBestaetigt: wurzel.leere("vorschaubilder")
            }
            Knopf {
                visible: z.modelData.id === "paketcache" && z.modelData.groesse > 0
                symbol: "terminal"
                text: Sprache.t("Aufräumen …", "Clean up …")
                // pacman -Sc behält installierte Versionen und fragt selbst nach.
                onGedrueckt: Quickshell.execDetached(["kitty", "--title", Sprache.t("Alte Pakete aufräumen", "Clean up old packages"), "--hold", "-e", "sudo", "pacman", "-Sc"])
            }
            Knopf {
                visible: z.modelData.id === "downloads"
                text: Sprache.t("Zeigen", "Show")
                onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", Quickshell.env("HOME") + "/Downloads"])
            }
        }
    }
    Zeile {
        visible: wurzel.d !== null && wurzel.d.verwaist.length > 0
        symbol: "link_off"
        titel: Sprache.t("Nicht mehr gebrauchte Pakete", "Packages no longer needed")
        zeile: (wurzel.d?.verwaist.length ?? 0) + Sprache.t(" Pakete, die nur für Entferntes installiert wurden: ", " packages installed only for removed ones: ") + (wurzel.d?.verwaist.slice(0, 4).join(", ") ?? "") + ((wurzel.d?.verwaist.length ?? 0) > 4 ? " …" : "")
        Knopf {
            symbol: "terminal"
            text: Sprache.t("Entfernen …", "Remove …")
            // pacman zeigt die Liste und fragt selbst nach (kein --noconfirm).
            onGedrueckt: Quickshell.execDetached(["kitty", "--title", Sprache.t("Pakete entfernen", "Remove packages"), "--hold", "-e", "sudo", "pacman", "-Rns"].concat(wurzel.d.verwaist))
        }
    }
    Knopf {
        Layout.alignment: Qt.AlignRight
        Layout.topMargin: 6
        symbol: "refresh"
        text: wurzel.laedt ? Sprache.t("Messe …", "Measuring …") : Sprache.t("Neu messen", "Measure again")
        enabled: !wurzel.laedt
        onGedrueckt: wurzel.lies()
    }
}
