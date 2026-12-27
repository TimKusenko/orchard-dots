import QtQuick
import qs.dienste
import qs.bausteine
import "Schreiben.js" as Schreiben

// Galerieansicht: Notizen als Karten mit dem ersten Bild und einigen Zeilen Text.
// Bilder werden klein und im Hintergrund geladen, damit die Liste auch auf schwachen Rechnern flüssig bleibt.
GridView {
    id: wurzel

    property string gewaehlt: ""
    property var stellen: ({})
    property string hervor: ""
    property string wurzelPfad: ""
    property var titelVon: n => n.titel
    signal oeffne(string pfad)
    signal menue(var notiz, real x, real y)

    readonly property int spalten: Math.max(2, Math.floor(width / 130))
    cellWidth: Math.floor(width / spalten)
    cellHeight: 176
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: 400

    function bildPfad(n) {
        if (!n.bild)
            return "";
        let b = n.bild;
        try {
            b = decodeURIComponent(b);
        } catch (e) {}
        const ordner = n.ordner ? n.ordner + "/" : "";
        return "file://" + wurzelPfad.replace(/\/$/, "") + "/" + ordner + b;
    }

    delegate: Item {
        id: karte
        required property var modelData
        readonly property var n: modelData
        readonly property bool an: wurzel.gewaehlt === n.pfad
        width: wurzel.cellWidth
        height: wurzel.cellHeight
        Rectangle {
            id: flaeche
            anchors.fill: parent
            anchors.margins: 5
            radius: Optik.kartenRundung
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, maus.containsMouse ? 0.08 : 0.05) : Qt.rgba(0, 0, 0, maus.containsMouse ? 0.06 : 0.035)
            border.width: karte.an ? 2 : 1
            border.color: karte.an ? Optik.akzent : Optik.linie
            clip: true
            Image {
                id: bild
                visible: status === Image.Ready
                width: parent.width
                height: 72
                source: wurzel.bildPfad(karte.n)
                sourceSize.width: 300
                sourceSize.height: 170
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Column {
                x: 10
                y: bild.visible ? bild.height + 8 : 10
                width: parent.width - 20
                spacing: 4
                Row {
                    width: parent.width
                    spacing: 4
                    Symbol {
                        visible: karte.n.gruppe === "a"
                        name: "push_pin"
                        voll: true
                        groesse: 13
                        color: Optik.akzent
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Schrift {
                        width: parent.width - (karte.n.gruppe === "a" ? 17 : 0)
                        text: wurzel.hervor === "" ? wurzel.titelVon(karte.n) : Schreiben.markiere(wurzel.titelVon(karte.n), wurzel.hervor, Optik.akzent)
                        textFormat: wurzel.hervor === "" ? Text.PlainText : Text.StyledText
                        font.weight: Font.DemiBold
                        groesse: Optik.gross
                    }
                }
                Schrift {
                    width: parent.width
                    readonly property string roh: wurzel.stellen[karte.n.pfad] || karte.n.anfang || ""
                    text: wurzel.hervor === "" ? roh : Schreiben.markiere(roh, wurzel.hervor, Optik.akzent)
                    textFormat: wurzel.hervor === "" ? Text.PlainText : Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: bild.visible ? 3 : 6
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignTop
                    groesse: Optik.klein
                    leise: true
                }
            }
        }
        MouseArea {
            id: maus
            anchors.fill: flaeche
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                if (e.button === Qt.RightButton) {
                    const p = mapToItem(wurzel, e.x, e.y);
                    wurzel.menue(karte.n, p.x, p.y);
                } else
                    wurzel.oeffne(karte.n.pfad);
            }
        }
    }
}
