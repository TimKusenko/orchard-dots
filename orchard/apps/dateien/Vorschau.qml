import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Vorschau mit der Leertaste: Bilder, PDFs (Seite für Seite, über pdftoppm) und der Anfang von Textdateien
// als reiner Text. Bilder aus einem Archiv werden dafür kurz herausgeholt.
FocusScope {
    id: wurzel

    property var e: null
    property string pfad: ""
    property string inhalt: ""
    property string meldung: ""
    property bool gekuerzt: false
    property string bildDatei: "" // fertiges Bild: Datei selbst, PDF-Seite oder aus dem Archiv geholt
    property int seite: 1
    property int seiten: 0
    property int nr: 0 // Stelle im Ordner, zum Blättern mit der Maus
    property int anzahl: 0
    readonly property bool bild: e !== null && e.art === "bild"
    readonly property bool pdf: e !== null && e.art === "pdf"
    signal weiter(int um)
    signal oeffne
    signal geschlossen

    anchors.fill: parent
    visible: false
    z: 70

    function zeige(eintrag, p) {
        e = eintrag;
        pfad = p;
        inhalt = "";
        meldung = "";
        gekuerzt = false;
        bildDatei = "";
        seite = 1;
        seiten = 0;
        visible = true;
        forceActiveFocus();
        if (["text", "datei", "programm", "dokument"].indexOf(e.art) >= 0)
            lesen.rufe(["orchard-dateien", "text", "-"], Pfad.json({ pfad: p }));
        else if (bild && p.startsWith("archiv:"))
            lesen.rufe(["orchard-dateien", "archiv-hole", "-"], Pfad.json({ pfade: [p] }));
        else if (bild)
            bildDatei = p;
        else if (pdf && !p.startsWith("archiv:"))
            zeigeSeite(1);
        else
            lesen.abbrechen();
    }
    function zeigeSeite(n) {
        if (!pdf || n < 1 || (seiten > 0 && n > seiten))
            return;
        seite = n;
        lesen.rufe(["orchard-dateien", "vorschaubild", "-"], Pfad.json({ pfad: pfad, seite: n, groesse: Math.round(Math.max(rahmen.width, rahmen.height) * 1.25) }));
    }
    // Die eigene Vorschau-App, wenn es sie gibt, sonst das Standardprogramm des Systems.
    function inVorschau(p) {
        Quickshell.execDetached(["sh", "-c", 'if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/orchard/vorschau.qml" ]; then exec orchard-app vorschau "$1"; else exec xdg-open "$1"; fi', "sh", p]);
    }
    function zu() {
        visible = false;
        e = null;
        lesen.abbrechen();
        geschlossen();
    }
    Keys.onPressed: t => {
        t.accepted = true;
        if (t.key === Qt.Key_Escape || t.key === Qt.Key_Space)
            zu();
        else if (pdf && (t.key === Qt.Key_PageDown || t.key === Qt.Key_PageUp))
            zeigeSeite(seite + (t.key === Qt.Key_PageDown ? 1 : -1));
        else if (t.key === Qt.Key_Right || t.key === Qt.Key_Down)
            weiter(1);
        else if (t.key === Qt.Key_Left || t.key === Qt.Key_Up)
            weiter(-1);
        else if (t.key === Qt.Key_Return || t.key === Qt.Key_Enter) {
            zu();
            oeffne();
        }
    }
    Ruf {
        id: lesen
        onZeile: o => {
            if (o.text !== undefined) {
                wurzel.inhalt = o.text;
                wurzel.gekuerzt = o.gekuerzt === true;
            } else if (o.bild) {
                wurzel.bildDatei = o.bild;
                wurzel.seiten = o.seiten ?? 0;
            } else if (o.ergebnis?.ziel)
                wurzel.bildDatei = o.ergebnis.ziel;
        }
        onFertig: (code, meldung) => {
            if (code !== 0 && wurzel.visible)
                wurzel.meldung = meldung;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.6)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: w => w.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: parent.width - 80
        height: parent.height - 60
        radius: Optik.rundung
        color: Optik.dunkel ? "#1d1f24" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        MouseArea {
            anchors.fill: parent
        }
        Schrift {
            id: titel
            x: 20
            y: 10
            width: parent.width - 260
            text: Pfad.zeige(wurzel.e?.name ?? "")
            elide: Text.ElideMiddle
            stufe: "ueberschrift"
        }
        Schrift {
            // Größe und wo man im Ordner steht: „63,3 KB  ·  2 von 14“
            x: 20
            anchors.top: titel.bottom
            width: titel.width
            stufe: "klein"
            text: [wurzel.e && wurzel.e.art !== "ordner" ? Pfad.groesse(wurzel.e.groesse, Sprache.gebiet) : "", wurzel.anzahl > 1 && wurzel.nr > 0 ? Sprache.t("%1 von %2", "%1 of %2").arg(wurzel.nr).arg(wurzel.anzahl) : ""].filter(t => t !== "").join("  ·  ")
        }
        Row {
            anchors {
                right: parent.right
                rightMargin: 10
                verticalCenter: titel.verticalCenter
            }
            spacing: 4
            Knopf {
                visible: (wurzel.bild || wurzel.pdf) && !wurzel.pfad.startsWith("archiv:")
                flach: true
                symbol: "preview"
                text: Sprache.t("In Vorschau", "In Preview")
                Accessible.name: Sprache.t("In der Vorschau-App öffnen (zum Bearbeiten, Markieren, Unterschreiben)", "Open in the Preview app (to edit, mark up, sign)")
                onGedrueckt: {
                    const p = wurzel.pfad;
                    wurzel.zu();
                    wurzel.inVorschau(p);
                }
            }
            Knopf {
                flach: true
                symbol: "open_in_new"
                Accessible.name: Sprache.t("Öffnen", "Open")
                onGedrueckt: {
                    wurzel.zu();
                    wurzel.oeffne();
                }
            }
            Knopf {
                flach: true
                symbol: "close"
                Accessible.name: Sprache.t("Schließen", "Close")
                onGedrueckt: wurzel.zu()
            }
        }
        Item {
            id: rahmen
            anchors {
                fill: parent
                topMargin: 62
                margins: 20
                leftMargin: wurzel.anzahl > 1 ? 64 : 20
                rightMargin: wurzel.anzahl > 1 ? 64 : 20
            }
            Image {
                id: foto
                anchors.fill: parent
                anchors.bottomMargin: wurzel.pdf ? 44 : 0
                source: wurzel.bildDatei !== "" ? Pfad.url(wurzel.bildDatei) : ""
                sourceSize: Qt.size(width, height)
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignHCenter
                asynchronous: true
                cache: false
                autoTransform: true
            }
            Flickable {
                anchors.fill: parent
                visible: wurzel.inhalt !== ""
                contentWidth: width
                contentHeight: text.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: text
                    width: parent.width
                    readOnly: true
                    activeFocusOnPress: false
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    color: Optik.text
                    font.family: "monospace"
                    font.pixelSize: Optik.gross
                    text: wurzel.inhalt + (wurzel.gekuerzt ? "\n\n" + Sprache.t("… nur der Anfang", "… beginning only") : "")
                }
            }
            // PDF: Seiten blättern
            Row {
                visible: wurzel.pdf && wurzel.seiten > 1
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 10
                Knopf {
                    flach: true
                    symbol: "chevron_left"
                    enabled: wurzel.seite > 1
                    Accessible.name: Sprache.t("Vorige Seite", "Previous page")
                    onGedrueckt: wurzel.zeigeSeite(wurzel.seite - 1)
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Seite %1 von %2", "Page %1 of %2").arg(wurzel.seite).arg(wurzel.seiten)
                    leise: true
                    font.features: ({ tnum: 1 })
                }
                Knopf {
                    flach: true
                    symbol: "chevron_right"
                    enabled: wurzel.seite < wurzel.seiten
                    Accessible.name: Sprache.t("Nächste Seite", "Next page")
                    onGedrueckt: wurzel.zeigeSeite(wurzel.seite + 1)
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 12
                visible: wurzel.inhalt === "" && foto.status !== Image.Ready && foto.status !== Image.Loading
                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: Pfad.symbol(wurzel.e?.art ?? "")
                    voll: wurzel.e?.art === "ordner"
                    groesse: 110
                    color: wurzel.e?.art === "ordner" ? Optik.akzent : Optik.leise
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    leise: true
                    text: wurzel.e?.art === "ordner" ? Sprache.t("Ordner", "Folder") : Pfad.groesse(wurzel.e?.groesse ?? 0, Sprache.gebiet)
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: text !== ""
                    leise: true
                    text: foto.status === Image.Error ? Sprache.t("Dieses Bild lässt sich nicht anzeigen.", "This image cannot be shown.") : wurzel.meldung !== "" ? wurzel.meldung : lesen.laeuft ? Sprache.t("Wird vorbereitet …", "Preparing …") : ""
                }
            }
        }
        // Blättern mit der Maus: runde Knöpfe links und rechts (wie ← und → auf der Tastatur)
        Knopf {
            visible: wurzel.anzahl > 1
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: rahmen.verticalCenter
            width: 40
            height: 40
            symbol: "chevron_left"
            symbolGroesse: 22
            enabled: wurzel.nr > 1
            Accessible.name: Sprache.t("Vorige Datei", "Previous file")
            onGedrueckt: wurzel.weiter(-1)
        }
        Knopf {
            visible: wurzel.anzahl > 1
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: rahmen.verticalCenter
            width: 40
            height: 40
            symbol: "chevron_right"
            symbolGroesse: 22
            enabled: wurzel.nr < wurzel.anzahl
            Accessible.name: Sprache.t("Nächste Datei", "Next file")
            onGedrueckt: wurzel.weiter(1)
        }
    }
}
