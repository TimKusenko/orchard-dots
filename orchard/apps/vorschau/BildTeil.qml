import QtQuick
import qs.dienste
import qs.bausteine
import "../dateien" as D
import "../rechner" as R

// Bilder in der Vorschau: Bildbearbeitung mit Markierleiste, Größe ändern, Exportieren und Sichern.
FocusScope {
    id: wurzel

    required property var vorschau
    property alias bb: bearbeitung
    readonly property bool geaendert: bearbeitung.geaendert

    function frageSichern(als) {
        if (!bearbeitung.geaendert && als !== "export")
            return;
        const w = als === "kopie" ? "kopie" : als === "ersetzen" ? "ueberschreiben" : Einstellungen.wert("vorschau.sichern", "frage");
        if (w === "frage")
            sichernBlatt.auf();
        else
            bearbeitung.sichern(w === "ueberschreiben", "");
    }
    function exportieren() {
        exportBlatt.format = ({ jpg: "jpeg", jpeg: "jpeg", webp: "webp", tif: "tiff", tiff: "tiff", bmp: "bmp" })[vorschau.pfad.slice(vorschau.pfad.lastIndexOf(".") + 1).toLowerCase()] ?? "png";
        exportBlatt.auf();
    }
    function unterschreiben() {
        unterschriften.waehle();
    }
    function groesse() {
        groesseBlatt.b = bearbeitung.endB;
        groesseBlatt.auf();
    }

    Bildbearbeitung {
        id: bearbeitung
        anchors.fill: parent
        anchors.topMargin: wurzel.vorschau.markieren ? 60 : 0
        focus: true
        pfad: wurzel.vorschau.pfad
        onGespeichert: p => {
            wurzel.vorschau.geaendert = false;
            if (p !== wurzel.vorschau.pfad)
                wurzel.vorschau.oeffne(p);
        }
        onMeldung: t => wurzel.vorschau.melde(t)
        onGeaendertChanged: wurzel.vorschau.geaendert = geaendert
    }
    Markierleiste {
        visible: wurzel.vorschau.markieren
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        z: 20
        werkzeuge: ["auswahl", "text", "rechteck", "ellipse", "pfeil", "linie", "stift", "unterschrift", "zuschneiden"]
        werkzeug: bearbeitung.werkzeug
        farbe: bearbeitung.farbe
        breite: bearbeitung.breite
        rueckgaengig: bearbeitung.kannZurueck
        loeschbar: bearbeitung.gewaehlt >= 0
        onGewaehlt: w => w === "unterschrift" ? unterschriften.waehle() : bearbeitung.waehleWerkzeug(w)
        onFarbeGewaehlt: f => {
            bearbeitung.farbe = f;
            const a = bearbeitung.anmerkungen[bearbeitung.gewaehlt];
            if (a) {
                const n = JSON.parse(JSON.stringify(a));
                n.farbe = String(f);
                bearbeitung.aendere(bearbeitung.gewaehlt, n);
            }
        }
        onBreiteGewaehlt: b => bearbeitung.breite = b
        onZurueck: bearbeitung.zurueck()
        onLoeschen: bearbeitung.entferne(bearbeitung.gewaehlt)
    }
    Unterschriften {
        id: unterschriften
        onGewaehlt: u => {
            const b = 0.3, h = b * bearbeitung.natB / u.verhaeltnis / Math.max(1, bearbeitung.natH);
            bearbeitung.neu({ art: "unterschrift", farbe: u.farbe ?? "#1a3a8a", breite: 1.6, zuege: u.zuege, x: 0.6, y: Math.max(0, 0.85 - h), b: b, h: h });
            bearbeitung.waehleWerkzeug("auswahl");
        }
    }
    // Größe der Zahl unten links
    Rectangle {
        visible: bearbeitung.bereit
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 16
        width: massText.implicitWidth + 22
        height: 28
        radius: 14
        color: Qt.rgba(0, 0, 0, 0.5)
        Schrift {
            id: massText
            anchors.centerIn: parent
            color: "#ffffff"
            groesse: Optik.klein
            text: bearbeitung.endB + " × " + bearbeitung.endH + " px"
        }
    }

    D.Blatt {
        id: groesseBlatt
        property int b: 0
        titel: Sprache.t("Größe ändern", "Adjust size")
        Row {
            spacing: 10
            Column {
                spacing: 4
                Schrift {
                    text: Sprache.t("Breite", "Width")
                    leise: true
                }
                Feld {
                    id: breitFeld
                    text: String(groesseBlatt.b)
                    onTextEdited: groesseBlatt.b = Math.max(1, Math.min(16000, parseInt(text) || 0))
                }
            }
            Column {
                spacing: 4
                Schrift {
                    text: Sprache.t("Höhe", "Height")
                    leise: true
                }
                Feld {
                    text: String(Math.round(groesseBlatt.b * bearbeitung.ausH / Math.max(1, bearbeitung.ausB)))
                    onTextEdited: groesseBlatt.b = Math.max(1, Math.round((parseInt(text) || 0) * bearbeitung.ausB / Math.max(1, bearbeitung.ausH)))
                }
            }
        }
        Schrift {
            text: Sprache.t("Das Seitenverhältnis bleibt.", "The aspect ratio is kept.")
            leise: true
            groesse: Optik.klein
        }
        Row {
            spacing: 6
            Repeater {
                model: [25, 50, 75, 100]
                Knopf {
                    required property int modelData
                    text: modelData + " %"
                    onGedrueckt: groesseBlatt.b = Math.round(bearbeitung.ausB * modelData / 100)
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: groesseBlatt.zu()
            }
            Knopf {
                aktiv: true
                text: Sprache.t("Übernehmen", "Apply")
                onGedrueckt: {
                    bearbeitung.setzeGroesse(groesseBlatt.b === Math.round(bearbeitung.ausB) ? 0 : groesseBlatt.b);
                    groesseBlatt.zu();
                }
            }
        }
    }
    D.Blatt {
        id: exportBlatt
        property string format: "png"
        property int qualitaet: 90
        titel: Sprache.t("Exportieren", "Export")
        R.Wahl {
            werte: [["png", "PNG", "PNG", ""], ["jpeg", "JPEG", "JPEG", ""], ["webp", "WebP", "WebP", ""], ["tiff", "TIFF", "TIFF", ""], ["bmp", "BMP", "BMP", ""]]
            wert: exportBlatt.format
            onGewaehlt: id => exportBlatt.format = id
        }
        Column {
            visible: exportBlatt.format === "jpeg" || exportBlatt.format === "webp"
            width: parent.width
            spacing: 4
            Schrift {
                text: Sprache.t("Qualität: %1", "Quality: %1").arg(exportBlatt.qualitaet)
                leise: true
            }
            Regler {
                width: parent.width
                wert: (exportBlatt.qualitaet - 30) / 70
                onBewegt: w => exportBlatt.qualitaet = Math.round(30 + w * 70)
            }
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Wird als neue Datei neben dem Original gesichert.", "Saved as a new file next to the original.")
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: exportBlatt.zu()
            }
            Knopf {
                aktiv: true
                symbol: "ios_share"
                text: Sprache.t("Exportieren", "Export")
                onGedrueckt: {
                    exportBlatt.zu();
                    bearbeitung.sichern(false, exportBlatt.format, exportBlatt.qualitaet);
                }
            }
        }
    }
    D.Blatt {
        id: sichernBlatt
        titel: Sprache.t("„%1“ sichern", "Save “%1”").arg(wurzel.vorschau.name)
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            text: Sprache.t("Als Kopie bleibt das Original, wie es war. Ersetzen schreibt die Änderungen in die Datei selbst.", "A copy leaves the original as it was. Replace writes the changes into the file itself.")
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: {
                    sichernBlatt.zu();
                    wurzel.vorschau.sichernAbgebrochen();
                }
            }
            Knopf {
                text: Sprache.t("Original ersetzen", "Replace original")
                onGedrueckt: {
                    sichernBlatt.zu();
                    bearbeitung.sichern(true, "");
                }
            }
            Knopf {
                aktiv: true
                symbol: "file_copy"
                text: Sprache.t("Als Kopie", "As a copy")
                onGedrueckt: {
                    sichernBlatt.zu();
                    bearbeitung.sichern(false, "");
                }
            }
        }
    }

    component Feld: Rectangle {
        property alias text: eingabe.text
        signal textEdited
        width: 110
        height: 36
        radius: 10
        color: Optik.erhoben
        border.width: eingabe.activeFocus ? 2 : 1
        border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
        TextInput {
            id: eingabe
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            color: Optik.text
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            validator: IntValidator {
                bottom: 1
                top: 16000
            }
            selectByMouse: true
            onTextEdited: parent.textEdited()
        }
    }
}
