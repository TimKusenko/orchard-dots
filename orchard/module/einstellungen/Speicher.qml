import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Speicher: farbiger Balken nach Art (System, Programme, Fotos …), Liste mit Größen, Aufräumen.
// Die Aufteilung kommt sofort aus dem Zwischenspeicher und wird im Hintergrund neu gemessen, wenn sie alt ist.
// Pakete räumt pacman im Terminal auf und fragt dort selbst nach; alles andere betrifft nur eigene Dateien.
ColumnLayout {
    id: wurzel

    property var d: null
    property var kategorien: null
    readonly property bool laedt: abfrage.running
    readonly property bool misst: messen.running
    spacing: 4

    function lies() {
        if (!abfrage.running)
            abfrage.running = true;
    }
    function miss() {
        if (!messen.running)
            messen.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["orchard-system", "speicher"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.d = JSON.parse(text);
                    if (wurzel.d.aufteilung)
                        wurzel.kategorien = wurzel.d.aufteilung;
                    // Älter als zehn Minuten oder noch nie gemessen: im Hintergrund nachmessen.
                    if (wurzel.d.alter === null || wurzel.d.alter > 600)
                        wurzel.miss();
                } catch (e) {}
            }
        }
    }
    Process {
        id: messen
        command: ["orchard-system", "speicher-messen"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.kategorien = JSON.parse(text).aufteilung;
                } catch (e) {}
            }
        }
    }
    Process {
        id: leeren
        onExited: {
            wurzel.lies();
            wurzel.miss();
        }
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
    // Feste Farben je Art (wie Kalenderfarben): gut unterscheidbar, im Dunkeln etwas heller.
    readonly property var arten: ({
            system: ["#8a94a6", "#9aa4b6", Sprache.t("System", "System"), Sprache.t("Kernel, Bibliotheken und Systempakete", "Kernel, libraries and system packages"), "settings"],
            programme: ["#5b8def", "#74a0f5", Sprache.t("Programme", "Apps"), Sprache.t("Installierte Programme, auch Flatpak", "Installed apps, including Flatpak"), "apps"],
            fotos: ["#f2a93b", "#f5b95a", Sprache.t("Fotos", "Photos"), "", "photo_library"],
            videos: ["#e0577a", "#ea7593", Sprache.t("Videos", "Videos"), "", "movie"],
            musik: ["#ef5b4c", "#f37a6d", Sprache.t("Musik", "Music"), "", "music_note"],
            dokumente: ["#3aa676", "#52bd8c", Sprache.t("Dokumente", "Documents"), Sprache.t("Mit Schreibtisch", "Including desktop"), "description"],
            downloads: ["#14a3a3", "#2bbaba", Sprache.t("Downloads", "Downloads"), "", "download"],
            cache: ["#8b5cf6", "#a07cf8", Sprache.t("Zwischenspeicher", "Caches"), Sprache.t("Programme und alte Pakete, entsteht bei Bedarf neu", "Apps and old packages, recreated when needed"), "cached"],
            papierkorb: ["#b07d56", "#c4936d", Sprache.t("Papierkorb", "Trash"), "", "delete"],
            sonstiges: ["#5f6675", "#757c8b", Sprache.t("Sonstiges", "Other"), Sprache.t("Einstellungen, Programmdaten und Dateien anderer Nutzer", "Settings, app data and other users' files"), "more_horiz"]
        })
    function farbe(id) {
        return (arten[id] ?? arten.sonstiges)[Optik.dunkel ? 1 : 0];
    }
    readonly property real gesamt: d ? d.platten.reduce((s, p) => s + p.groesse, 0) : 0
    readonly property real frei: d ? d.platten.reduce((s, p) => s + p.frei, 0) : 0
    function teil(id) {
        return d ? d.teile.find(t => t.id === id) : undefined;
    }

    // --- Kopf: belegt / frei ---
    RowLayout {
        Layout.fillWidth: true
        visible: wurzel.d !== null
        Schrift {
            Layout.fillWidth: true
            font.weight: Font.DemiBold
            groesse: Optik.gross + 2
            text: wurzel.groesse(wurzel.gesamt - wurzel.frei) + Sprache.t(" von ", " of ") + wurzel.groesse(wurzel.gesamt) + Sprache.t(" belegt", " used")
        }
        Schrift {
            leise: true
            font.features: ({ tnum: 1 })
            text: wurzel.groesse(wurzel.frei) + Sprache.t(" frei", " free")
        }
    }
    // --- Farbiger Balken ---
    Item {
        Layout.fillWidth: true
        Layout.topMargin: 6
        implicitHeight: 18
        visible: wurzel.d !== null
        Rectangle {
            id: rahmen
            anchors.fill: parent
            radius: 9
            color: Optik.erhoben
            border.width: 1
            border.color: Optik.linie
            clip: true
            Row {
                anchors.fill: parent
                anchors.margins: 1
                Repeater {
                    model: wurzel.kategorien ?? []
                    Rectangle {
                        required property var modelData
                        height: parent.height
                        width: wurzel.gesamt > 0 ? Math.max(modelData.groesse > 0 ? 2 : 0, (rahmen.width - 2) * modelData.groesse / wurzel.gesamt) : 0
                        color: wurzel.farbe(modelData.id)
                        Behavior on width {
                            enabled: Bewegung.an
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }
        // Ohne Aufteilung: einfacher Balken für die Belegung
        Rectangle {
            visible: wurzel.kategorien === null && wurzel.gesamt > 0
            height: parent.height
            width: Math.max(height, parent.width * (wurzel.gesamt - wurzel.frei) / wurzel.gesamt)
            radius: 9
            color: Optik.akzent
            opacity: 0.6
        }
    }
    // --- Legende ---
    Flow {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 14
        visible: wurzel.kategorien !== null
        Repeater {
            model: (wurzel.kategorien ?? []).filter(k => k.groesse > 0)
            Row {
                required property var modelData
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    radius: 5
                    color: wurzel.farbe(parent.modelData.id)
                }
                Schrift {
                    text: (wurzel.arten[parent.modelData.id] ?? wurzel.arten.sonstiges)[2]
                    groesse: Optik.klein
                    leise: true
                }
            }
        }
    }
    Schrift {
        visible: wurzel.d === null || (wurzel.kategorien === null && wurzel.misst)
        leise: true
        text: Sprache.t("Messe …", "Measuring …")
    }

    // --- Liste nach Größe ---
    Ueberschrift {
        visible: wurzel.kategorien !== null
        text: Sprache.t("Nach Art", "By type")
    }
    Repeater {
        model: (wurzel.kategorien ?? []).filter(k => k.groesse > 0).sort((a, b) => b.groesse - a.groesse)
        Zeile {
            id: z
            required property var modelData
            readonly property var a: wurzel.arten[modelData.id] ?? wurzel.arten.sonstiges
            symbol: a[4]
            titel: a[2]
            zeile: [wurzel.groesse(modelData.groesse), a[3]].filter(t => t !== "").join(" · ")
            Knopf {
                visible: !!z.modelData.pfad && z.modelData.groesse > 0
                text: Sprache.t("Zeigen", "Show")
                onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", z.modelData.pfad])
            }
        }
    }

    // --- Aufräumen ---
    Ueberschrift {
        visible: wurzel.d !== null
        text: Sprache.t("Aufräumen", "Clean up")
    }
    Zeile {
        visible: (wurzel.teil("papierkorb")?.groesse ?? 0) > 8192
        symbol: "delete"
        titel: Sprache.t("Papierkorb leeren", "Empty trash")
        zeile: wurzel.groesse(wurzel.teil("papierkorb")?.groesse ?? 0)
        Bestaetigen {
            text: Sprache.t("Leeren", "Empty")
            frage: Sprache.t("Endgültig löschen?", "Delete for good?")
            ja: Sprache.t("Löschen", "Delete")
            onBestaetigt: wurzel.leere("papierkorb")
        }
    }
    Zeile {
        visible: (wurzel.teil("cache")?.groesse ?? 0) > 50e6
        symbol: "cached"
        titel: Sprache.t("Zwischenspeicher leeren", "Clear caches")
        zeile: (wurzel.teil("cache")?.ganz !== false ? "" : Sprache.t("mindestens ", "at least ")) + wurzel.groesse(wurzel.teil("cache")?.groesse ?? 0) + Sprache.t(" · Programme legen ihn bei Bedarf neu an. Daten von Orchard (Musik, Mail, Cloud) bleiben.", " · Apps recreate it when needed. Orchard data (music, mail, cloud) stays.")
        Bestaetigen {
            text: Sprache.t("Leeren", "Clear")
            frage: Sprache.t("Zwischenspeicher leeren?", "Clear caches?")
            ja: Sprache.t("Leeren", "Clear")
            gefahr: false
            onBestaetigt: wurzel.leere("cache")
        }
    }
    Zeile {
        visible: (wurzel.teil("vorschaubilder")?.groesse ?? 0) > 20e6
        symbol: "photo_library"
        titel: Sprache.t("Vorschaubilder löschen", "Delete thumbnails")
        zeile: wurzel.groesse(wurzel.teil("vorschaubilder")?.groesse ?? 0) + Sprache.t(" · entstehen bei Bedarf neu", " · recreated when needed")
        Bestaetigen {
            text: Sprache.t("Leeren", "Empty")
            gefahr: false
            onBestaetigt: wurzel.leere("vorschaubilder")
        }
    }
    Zeile {
        visible: (wurzel.teil("paketcache")?.groesse ?? 0) > 0
        symbol: "inventory_2"
        titel: Sprache.t("Alte Pakete", "Old packages")
        zeile: wurzel.groesse(wurzel.teil("paketcache")?.groesse ?? 0) + Sprache.t(" · heruntergeladene Updates; die installierten Versionen bleiben für ein Zurück", " · downloaded updates; installed versions stay for going back")
        Knopf {
            symbol: "terminal"
            text: Sprache.t("Aufräumen …", "Clean up …")
            // pacman -Sc behält installierte Versionen und fragt selbst nach.
            onGedrueckt: Quickshell.execDetached(["kitty", "--title", Sprache.t("Alte Pakete aufräumen", "Clean up old packages"), "--hold", "-e", "sudo", "pacman", "-Sc"])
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
    Zeile {
        visible: wurzel.d !== null && (wurzel.teil("downloads")?.groesse ?? 0) > 1e9
        symbol: "download"
        titel: Sprache.t("Downloads durchsehen", "Review downloads")
        zeile: wurzel.groesse(wurzel.teil("downloads")?.groesse ?? 0)
        Knopf {
            text: Sprache.t("Zeigen", "Show")
            onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", Quickshell.env("HOME") + "/Downloads"])
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Schrift {
            Layout.fillWidth: true
            leise: true
            groesse: Optik.klein
            text: wurzel.misst ? Sprache.t("Misst im Hintergrund …", "Measuring in the background …") : ""
        }
        Knopf {
            symbol: "refresh"
            text: wurzel.laedt || wurzel.misst ? Sprache.t("Messe …", "Measuring …") : Sprache.t("Neu messen", "Measure again")
            enabled: !wurzel.laedt && !wurzel.misst
            onGedrueckt: {
                wurzel.lies();
                wurzel.miss();
            }
        }
    }
}
