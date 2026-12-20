import QtQuick
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Vorschau mit der Leertaste: Bilder und der Anfang von Textdateien, immer als reiner Text.
FocusScope {
    id: wurzel

    property var e: null
    property string pfad: ""
    property string inhalt: ""
    property string meldung: ""
    property bool gekuerzt: false
    readonly property bool bild: e !== null && e.art === "bild"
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
        visible = true;
        forceActiveFocus();
        if (["text", "datei", "programm", "dokument"].indexOf(e.art) >= 0)
            lesen.rufe(["orchard-dateien", "text", "-"], Pfad.json({ pfad: p }));
        else
            lesen.abbrechen();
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
            wurzel.inhalt = o.text ?? "";
            wurzel.gekuerzt = o.gekuerzt === true;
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
            y: 14
            width: parent.width - 140
            text: Pfad.zeige(wurzel.e?.name ?? "")
            elide: Text.ElideMiddle
            groesse: Optik.gross + 2
            font.weight: Font.DemiBold
        }
        Row {
            anchors {
                right: parent.right
                rightMargin: 10
                verticalCenter: titel.verticalCenter
            }
            spacing: 4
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
                topMargin: 50
                margins: 20
            }
            Image {
                id: foto
                anchors.fill: parent
                source: wurzel.bild ? Pfad.url(wurzel.pfad) : ""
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
                    text: foto.status === Image.Error ? Sprache.t("Dieses Bild lässt sich nicht anzeigen.", "This image cannot be shown.") : wurzel.meldung
                }
            }
        }
    }
}
