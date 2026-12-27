import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Quellen: woher die Gesundheitsdaten kommen. Exporte werden gefunden (Downloads & Co.) oder gewählt und eingelesen;
// je Quelle steht, wie man den Export bekommt, was zuletzt kam, und die Daten lassen sich wieder löschen.
Seite {
    id: wurzel

    property var quellen: []
    property var funde: []
    property bool sucht: false
    property string loeschen: "" // Quelle, deren Löschen gerade nachgefragt wird
    readonly property string heim: Quickshell.env("HOME") || ""

    // Wie man an den Export kommt – nur über Exporte, ohne Konto und ohne Cloud.
    readonly property var anleitung: ({
            xml: [Sprache.t("Auf dem iPhone: Health-App → Profilbild → „Alle Gesundheitsdaten exportieren“. Die Datei export.zip hierher schicken (z. B. per Kabel oder Cloud-Ordner) und einlesen.", "On the iPhone: Health app → profile picture → “Export All Health Data”. Send export.zip here (e.g. by cable or a cloud folder) and import it."), "smartphone"],
            hc: [Sprache.t("Auf Android: Einstellungen → Health Connect → Daten und Zugriff → „Exportieren“ (Android 14+). Die ZIP-Datei mit der Datenbank einlesen.", "On Android: Settings → Health Connect → Data and access → “Export” (Android 14+). Import the ZIP file with the database."), "android"],
            takeout: [Sprache.t("Bei takeout.google.com nur „Fit“ auswählen und herunterladen. Das ZIP oder den entpackten Ordner einlesen.", "At takeout.google.com select only “Fit” and download it. Import the ZIP or the unpacked folder."), "cloud_download"],
            huawei: [Sprache.t("In Huawei Health: Ich → Datenschutz-Center → „Daten anfordern“. Die ZIP kommt mit Passwort – bitte erst entpacken und den Ordner wählen.", "In Huawei Health: Me → Privacy center → “Request data”. The ZIP is password protected – please unpack it first and choose the folder."), "watch"],
            gadgetbridge: [Sprache.t("In Gadgetbridge: Einstellungen → Datenbank-Verwaltung → „Datenbank exportieren“ (oder die Sicherungs-ZIP). Die Datei Gadgetbridge einlesen.", "In Gadgetbridge: Settings → Database management → “Export database” (or the backup ZIP). Import the Gadgetbridge file."), "bluetooth"]
        })

    function symbolVon(id) {
        return anleitung[id] ? anleitung[id][1] : "description";
    }
    function anleitungVon(id) {
        return anleitung[id] ? anleitung[id][0] : "";
    }
    function lade() {
        Alltag.hole("alltag", "quellen", {}, o => wurzel.quellen = (o.quellen ?? []).filter(q => q.id !== "strava"));
    }
    function suche() {
        sucht = true;
        Alltag.hole("alltag", "suche_exporte", {}, o => {
            wurzel.funde = o.funde ?? [];
            wurzel.sucht = false;
        });
    }
    function kurz(p) {
        return heim !== "" && p.startsWith(heim + "/") ? "~" + p.slice(heim.length) : p;
    }
    function groesse(b) {
        return b > 1e9 ? Alltag.zahl(b / 1e9, 1) + " GB" : b > 1e6 ? Alltag.zahl(b / 1e6, 0) + " MB" : b > 0 ? Alltag.zahl(Math.max(1, b / 1e3), 0) + " kB" : "";
    }
    onVisibleChanged: if (visible) {
        lade();
        suche();
    }
    Component.onCompleted: {
        lade();
        suche();
    }
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    aktionen: [
        Knopf {
            symbol: "folder_open"
            text: Sprache.t("Ordner …", "Folder …")
            enabled: !Alltag.importLaeuft
            onGedrueckt: ordnerWahl.oeffne(wurzel.heim + "/Downloads")
        },
        Knopf {
            symbol: "upload_file"
            text: Sprache.t("Datei einlesen …", "Import file …")
            aktiv: true
            enabled: !Alltag.importLaeuft
            onGedrueckt: dateiWahl.open()
        }
    ]

    // Datenschutz in einem Satz
    Karte {
        Layout.fillWidth: true
        implicitHeight: schutz.implicitHeight + 28
        RowLayout {
            id: schutz
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 12
            Symbol {
                name: "lock"
                groesse: 22
                color: Optik.gut
                Layout.alignment: Qt.AlignTop
            }
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Gesundheitsdaten bleiben auf diesem Rechner: Alltag liest die Exporte selbst und speichert nur Tageswerte und Trainings in einem privaten Ordner. Nichts geht an Dritte, es gibt keine Konten und keine Cloud.",
                                "Health data stays on this computer: Everyday reads the exports itself and stores only daily values and workouts in a private folder. Nothing goes to third parties; there are no accounts and no cloud.")
                wrapMode: Text.Wrap
            }
        }
    }

    // Laufender Import
    Karte {
        visible: Alltag.importLaeuft
        Layout.fillWidth: true
        implicitHeight: 86
        ColumnLayout {
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 8
            RowLayout {
                Schrift {
                    Layout.fillWidth: true
                    text: Alltag.importSchritt
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Schrift {
                    text: Math.round(Alltag.importAnteil * 100) + " %"
                    leise: true
                }
                Knopf {
                    flach: true
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: Alltag.importAbbrechen()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: Qt.alpha(Optik.akzent, 0.16)
                Rectangle {
                    width: parent.width * Alltag.importAnteil
                    height: parent.height
                    radius: 3
                    color: Optik.akzent
                }
            }
        }
    }

    // Gefundene Exporte
    Kachel {
        symbol: "search"
        titel: Sprache.t("Gefunden in Downloads, Dokumente und Schreibtisch", "Found in Downloads, Documents and Desktop")
        verweis: wurzel.sucht ? "" : Sprache.t("Neu suchen", "Search again")
        onVerweisGewaehlt: wurzel.suche()
        Schrift {
            visible: wurzel.funde.length === 0
            Layout.fillWidth: true
            text: wurzel.sucht ? Sprache.t("Suche …", "Searching …") : Sprache.t("Kein Export gefunden. Lege ihn in Downloads ab oder wähle ihn oben.", "No export found. Put it in Downloads or choose it above.")
            leise: true
            wrapMode: Text.Wrap
        }
        Repeater {
            model: wurzel.funde
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10
                Symbol {
                    name: wurzel.symbolVon(modelData.art)
                    groesse: 20
                    color: Optik.akzent
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData.name
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: wurzel.kurz(modelData.pfad) + "  ·  " + Alltag.datumKurz(new Date(modelData.zeit * 1000).toISOString().slice(0, 10)) + (modelData.groesse ? "  ·  " + wurzel.groesse(modelData.groesse) : "")
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideMiddle
                    }
                }
                Knopf {
                    text: Sprache.t("Einlesen", "Import")
                    enabled: !Alltag.importLaeuft
                    onGedrueckt: Alltag.importiere(modelData.pfad)
                }
            }
        }
    }

    // Die Quellen einzeln
    Schrift {
        Layout.topMargin: 6
        text: Sprache.t("Quellen", "Sources")
        font.weight: Font.DemiBold
        groesse: Optik.gross + 2
    }
    Repeater {
        model: wurzel.quellen
        Kachel {
            id: kachel
            required property var modelData
            readonly property var imp: modelData.import
            symbol: wurzel.symbolVon(modelData.id)
            titel: modelData.name
            ton: imp ? Optik.gut : Optik.leise
            Schrift {
                Layout.fillWidth: true
                text: kachel.imp ? Sprache.t("Zuletzt eingelesen %1 · %2 Tage (%3 bis %4) · %5 Trainings", "Last imported %1 · %2 days (%3 to %4) · %5 workouts").arg(Alltag.datumKurz(new Date(kachel.imp.zeit * 1000).toISOString().slice(0, 10))).arg(kachel.imp.tage).arg(Alltag.datumKurz(kachel.imp.von)).arg(Alltag.datumKurz(kachel.imp.bis)).arg(kachel.imp.trainings) : Sprache.t("Noch nicht eingelesen.", "Not imported yet.")
                font.weight: kachel.imp ? Font.DemiBold : Font.Normal
                wrapMode: Text.Wrap
            }
            Schrift {
                Layout.fillWidth: true
                text: wurzel.anleitungVon(kachel.modelData.id)
                leise: true
                groesse: Optik.klein + 1
                wrapMode: Text.Wrap
            }
            RowLayout {
                visible: kachel.imp !== null
                Layout.fillWidth: true
                Item {
                    Layout.fillWidth: true
                }
                Knopf {
                    visible: wurzel.loeschen === kachel.modelData.id
                    flach: true
                    text: Sprache.t("Behalten", "Keep")
                    onGedrueckt: wurzel.loeschen = ""
                }
                Knopf {
                    symbol: "delete"
                    flach: wurzel.loeschen !== kachel.modelData.id
                    farbe: wurzel.loeschen === kachel.modelData.id ? Optik.warnung : "transparent"
                    text: wurzel.loeschen === kachel.modelData.id ? Sprache.t("Wirklich alle Daten dieser Quelle löschen", "Really delete all data of this source") : Sprache.t("Daten löschen", "Delete data")
                    onGedrueckt: {
                        if (wurzel.loeschen !== kachel.modelData.id) {
                            wurzel.loeschen = kachel.modelData.id;
                            return;
                        }
                        wurzel.loeschen = "";
                        Alltag.tue("alltag", "quelle_loesche", { quelle: kachel.modelData.id }, () => Alltag.melde(Sprache.t("Gelöscht.", "Deleted."), true));
                    }
                }
            }
        }
    }

    FileDialog {
        id: dateiWahl
        title: Sprache.t("Export einlesen", "Import export")
        currentFolder: "file://" + wurzel.heim + "/Downloads"
        nameFilters: [Sprache.t("Exporte", "Exports") + " (*.zip *.xml *.db *.sqlite Gadgetbridge*)", Sprache.t("Alle Dateien", "All files") + " (*)"]
        onAccepted: Alltag.importiere(decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }
    blaetter: [
        Ordnerbrowser {
            id: ordnerWahl
            titel: Sprache.t("Entpackten Export wählen", "Choose an unpacked export")
            onGewaehlt: p => Alltag.importiere(p)
        },
        // Hineinziehen: eine Datei oder ein Ordner wird gleich eingelesen
        DropArea {
            anchors.fill: parent
            onDropped: d => {
                if (d.hasUrls && !Alltag.importLaeuft)
                    Alltag.importiere(decodeURIComponent(String(d.urls[0]).replace(/^file:\/\//, "")));
            }
        }
    ]
}
